using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>Search words for the exercise catalog: every word must match, a plural "s" is optional.</summary>
[TestClass]
public sealed class ExerciseSearchTermsTests
{
    private static readonly string[] SquatVariants = ["Squats", "Squat"];
    private static readonly string[] BarbellVariants = ["barbell"];
    private static readonly string[] AbsVariants = ["abs"];

    [TestMethod]
    public void SplitsWordsAndAddsTheSingularOfAPlural()
    {
        IReadOnlyList<IReadOnlyList<string>> words = ExerciseSearchTerms.Words("  Squats  barbell Squats abs ");

        Assert.HasCount(3, words);
        Assert.AreSequenceEqual(SquatVariants, words[0].ToArray());
        Assert.AreSequenceEqual(BarbellVariants, words[1].ToArray());
        // Shorter than four letters: the "s" stays.
        Assert.AreSequenceEqual(AbsVariants, words[2].ToArray());
    }

    [TestMethod]
    public void BlankSearchHasNoWords()
    {
        Assert.IsEmpty(ExerciseSearchTerms.Words(null));
        Assert.IsEmpty(ExerciseSearchTerms.Words("   "));
    }
}
