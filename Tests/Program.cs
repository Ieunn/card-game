using Encore.Client;
using Encore.Shared;

var data = Path.Combine(AppContext.BaseDirectory, "data");
if (args is ["--bench"])
{
    var benchmarks = new Benchmarks(new ClientContent(data, new Release("base")));
    benchmarks.Server();
    benchmarks.Practice();
    benchmarks.Save();
    await benchmarks.Clock();
    return;
}
var catalog = Catalog.Load(data);
new RulesTests(catalog).Run();
await Protocol.Check(data);
await new ClientTests(data).Run();
