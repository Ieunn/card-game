namespace Encore.Rules;

public static class RuleValidation
{
    static bool Identifier(string s) => s.Length > 0 && !char.IsDigit(s[0])
        && s.All(c => char.IsAsciiLetterOrDigit(c) || c == '_');

    static void Require(bool valid, string path)
    {
        if (!valid) throw new InvalidDataException($"Invalid rules at {path}");
    }

    public static bool ValidEffect(Effect f)
    {
        if (f.On is not ("sing" or "arrival" or "exit" or "farewell" or "record" or "coin" or
            "tails" or "encore" or "held" or "wait_exit" or "debut")) return false;
        if (f.To is not ("" or "pick" or "duo" or "all" or "others" or "oldest" or "neighbors"
            or "left" or "right" or "ends" or "random_other")) return false;
        if (f.When is not ("" or "third" or "first" or "behind" or "pair" or "solo" or "full" or "empty")
            || f.Per is not ("" or "stage" or "played" or "musicians" or "others" or "big" or "hand")
            || f.Pool is not (null or "all" or "singer" or "record")
            || f.Per == "big" && f.MinCost is null) return false;
        if (f.N is < 1 or > 20 || f.Flip is < 1 or > 20 || f.Price is < 0 or > 20
            || f.Less is < 0 or > 20 || f.MinCost is < 0 or > 20) return false;
        if (f.On == "tails" && f.Op != "lucky") return false;
        return f.Op switch
        {
            "gift" => f.Pool != null && f.N.HasValue,
            "choose" => f.Pool != null && f.N is >= 1 and <= 4,
            "summon" => f.Pool is null or "singer" && f.From is "" or "deck" && f.N.HasValue,
            "discount" => f.Pool is "singer" or "record" && f.N.HasValue,
            "lucky" => f.On == "tails" && f.N.HasValue,
            "cut" => f.On == "wait_exit" && f.N.HasValue,
            "grow" => f.On == "held" && f.N.HasValue,
            "return" => f.On == "exit",
            "draw" or "gain" or "steal" or "beats" or "spin" or "bounce" or "boost" or
                "scout" or "remaster" or "raise" or "tune" => f.N.HasValue,
            "exit" or "echo" or "chorus" or "revive" or "cash" or "repeat" or "copy" or "finals" or "swap" => true,
            _ => false
        };
    }

    internal static void Check(RuleBook book)
    {
        var s = book.Rules;
        Require(s.Schema is >= 0 and <= 200 && s.StageSize is >= 3 and <= 5 && s.StartStage >= 0
            && s.StartStage <= s.StageSize && s.Opening is >= 3 and <= 5 && s.DeckSize >= 2 * s.Opening
            && s.DeckSize <= 20 && s.HandLimit >= s.Opening && s.HandLimit <= 9 && s.Copies is > 0 and <= 200
            && s.Maximum is > 0 and <= 8 && s.Draw is > 0 and <= 200 && s.Goal is > 0 and <= 200
            && s.SoloRound is > 0 and <= 99 && s.EffectsLimit is > 0 and <= 200, "show");
        Require(s.StartBeats.Length == 2 && s.BonusDraw.Length == 2 && s.Gifts.Length == 2, "show.opening");
        for (int a = 0; a < 2; a++)
        {
            var gifts = s.Gifts[a];
            Require(s.StartBeats[a] >= 1 && s.StartBeats[a] <= s.Maximum && gifts != null
                && s.BonusDraw[a] >= 0 && s.BonusDraw[a] <= s.HandLimit - s.Opening - gifts.Length
                && gifts.All(id => id is not null && book.Cards.ContainsKey(id)), "show.gifts");
        }
        Require(s.Leads.Count is > 0 and <= 5 && s.Rivals.Count is > 0 and <= 5
            && s.Rivals.ContainsKey(s.Autoplay) && s.Rivals.ContainsKey(s.DefaultRival)
            && book.Presets.ContainsKey(s.DefaultSet), "show.defaults");
        var ids = new HashSet<string>();
        foreach (var (id, d) in book.Cards.Concat(s.Leads).Concat(s.Talents))
        {
            Require(d != null && Identifier(id) && ids.Add(id), id);
            Require(d!.Cost >= 0 && d.Cost <= s.Maximum && d.Value is not (< 1 or > 99)
                && (book.Cards.ContainsKey(id) || !d.Musician)
                && (d.Genre == "" || s.Genres.ContainsKey(d.Genre)), id);
            Require(d.Target is "" or "stage" or "pair" or "history" or "opposing"
                or "stage_any" or "played" or "past" or "ends", id + ".target");
            foreach (var fx in d.Effects)
                Require(fx != null && ValidEffect(fx)
                    && (fx.To is not ("pick" or "duo") || d.Target is "stage" or "pair")
                    && (fx.Op != "repeat" || d.Target == "history"), id + ".effects");
        }
        foreach (var (id, lead) in s.Leads)
            Require(s.Genres.ContainsKey(lead.Genre) && lead.Talents.Length == 2
                && lead.Talents.All(t => t is not null && s.Talents.ContainsKey(t)), "leads." + id);
        foreach (var (id, b) in book.Presets)
            Require(Identifier(id) && b != null && book.ValidBand(b), "sets." + id);
        foreach (var (id, r) in s.Rivals)
            Require(Identifier(id) && r != null && r.Trials is >= 1 and <= 12 && r.Depth is >= 1 and <= 3
                && r.Sets.Length > 0 && r.Sets.All(k => k != null && book.Presets.ContainsKey(k)), "rivals." + id);
        Require(book.Cards.Values.Count(d => d.Musician && d.Genre == "") >= Math.Max(2, s.StartStage)
            && book.Cards.Values.Any(d => !d.Musician), "cards.pool");
    }
}
