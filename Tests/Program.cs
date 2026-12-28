using Encore.Rules;

string path = Path.Combine(AppContext.BaseDirectory, "data");
var book = RuleBook.FromDirectory(path);
Console.WriteLine($"Rules {book.Signature}, {book.Cards.Count} cards");
Recordings.Check(book, path);
await Protocol.Check(path);
