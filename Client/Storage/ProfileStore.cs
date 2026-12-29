using System.Text.Json;
using System.Threading.Channels;
using Encore.Shared;

namespace Encore.Client;

// Only immutable serialized bytes cross to the writer. Rapid input replaces pending snapshots.
public sealed class ProfileStore : IDisposable
{
    readonly string _path;
    readonly Channel<byte[]> _pending = Channel.CreateBounded<byte[]>(new BoundedChannelOptions(1)
    {
        SingleReader = true, SingleWriter = true, FullMode = BoundedChannelFullMode.DropOldest
    });
    readonly Task _writer;
    string? _error;

    public ProfileStore(string path)
    {
        _path = path;
        _writer = WriteLoop();
    }

    public PlayerData? Read() => File.Exists(_path)
        ? JsonSerializer.Deserialize<PlayerData>(File.ReadAllBytes(_path), Data.Json) : null;

    public string? TakeError() => Interlocked.Exchange(ref _error, null);
    public void Save(PlayerData data) => _pending.Writer.TryWrite(Data.Encode(data));

    async Task WriteLoop()
    {
        var temp = _path + ".tmp";
        await foreach (var bytes in _pending.Reader.ReadAllAsync().ConfigureAwait(false))
        {
            try
            {
                File.WriteAllBytes(temp, bytes);
                File.Move(temp, _path, true);
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException)
            {
                Interlocked.Exchange(ref _error, e.Message);
            }
        }
    }

    public void Dispose()
    {
        _pending.Writer.TryComplete();
        _writer.GetAwaiter().GetResult();
    }
}
