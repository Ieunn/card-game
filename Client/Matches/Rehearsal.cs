using Encore.Rules;
using Encore.Shared;

namespace Encore.Client;

internal sealed class Rehearsal(Lesson score)
{
    public void Arrange(Table table, int goal)
    {
        table.Opening = false;
        table.Used = true;
        table.Rounds = [.. score.Rounds];
        table.Stage.Clear();
        for (int side = 0; side < 2; side++)
        {
            table.Hearts[side] = Math.Max(0, goal - score.Needed[side]);
            table.Hands[side].Clear();
            table.Decks[side] = [.. table.Lists[side]];
            foreach (var id in score.Hands[side])
            {
                table.Hands[side].Add(table.Make(id));
                table.Decks[side].Remove(id);
            }
        }
        foreach (var id in score.Next) table.Decks[0].Remove(id);
        table.Decks[0].AddRange(score.Next.Reverse());
        table.Beats = score.Beats;
        table.Base = [.. table.Hearts];
    }

    public double Pause(Table t) => t.Turn == 1 && t.Played < score.Pauses.Length ? score.Pauses[t.Played] : 0;

    public Move? Scripted(Table t, Actions moves)
    {
        if (t.Turn != 1 || t.Played >= score.RivalScript.Length) return null;
        var action = score.RivalScript[t.Played];
        if (action.Action == LessonAction.Pass) return Move.EndTurn;
        var row = action.Action == LessonAction.Stage ? t.Stage : t.Hands[1];
        foreach (var c in row)
        {
            if (c.Id != action.Card) continue;
            var play = new Move.Play(c.Uid);
            if (moves.Legal(t, play)) return play;
        }
        return Move.EndTurn;
    }
}
