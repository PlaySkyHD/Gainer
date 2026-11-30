using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>Search words for the exercise catalog: every word must match, a plural "s" is optional.</summary>
[TestClass]
public sealed class ExerciseSearchTermsTests
{
    [TestMethod]
    public void SplitsWordsAndAddsTheSingularOfAPlural()
    {
        IReadOnlyList<IReadOnlyList<string>> words = ExerciseSearchTerms.Words("  Squats  barbell Squats abs ");

        Assert.HasCount(3, words);
        Assert.AreSequenceEqual(new[] { "Squats", "Squat" }, words[0].ToArray());
        Assert.AreSequenceEqual(new[] { "barbell" }, words[1].ToArray());
        // Shorter than four letters: the "s" stays.
        Assert.AreSequenceEqual(new[] { "abs" }, words[2].ToArray());
    }

    [TestMethod]
    public void BlankSearchHasNoWords()
    {
        Assert.IsEmpty(ExerciseSearchTerms.Words(null));
        Assert.IsEmpty(ExerciseSearchTerms.Words("   "));
    }
}
