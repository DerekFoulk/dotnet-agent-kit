using Bookmarks.Domain;
using Bookmarks.Infrastructure;
using Bookmarks.TestDatabase;
using Microsoft.EntityFrameworkCore;

namespace Bookmarks.IntegrationTests;

/// <summary>The repository against SQL Server, the engine the app runs on, with a new database for each test (DAT-005).</summary>
public sealed class EfBookmarkRepositoryTests
{
    private const string Owner = "alice";
    private static readonly DateTimeOffset s_now = new(2026, 11, 4, 12, 0, 0, TimeSpan.Zero);
    private readonly DbContextOptions<BookmarksDbContext> _options =
        new DbContextOptionsBuilder<BookmarksDbContext>().UseSqlServer(SqlServerTestDatabase.Create()).Options;

    [Fact]
    public async Task AddThenFindReturnsTheSameBookmark()
    {
        Bookmark bookmark = Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/a"), "A", s_now);
        await SaveAsync(bookmark);

        await using BookmarksDbContext db = new(_options);
        Bookmark? found = await new EfBookmarkRepository(db).FindAsync(Owner, bookmark.Id, TestContext.Current.CancellationToken);

        found.Should().NotBeNull();
        found!.OwnerId.Should().Be(Owner);
        found.Url.Should().Be(bookmark.Url);
        found.Title.Should().Be("A");
        found.CreatedAt.Should().Be(s_now);
    }

    [Fact]
    public async Task FindByUrlFindsTheSavedUrl()
    {
        Bookmark bookmark = Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/a"), "A", s_now);
        await SaveAsync(bookmark);

        await using BookmarksDbContext db = new(_options);
        Bookmark? found = await new EfBookmarkRepository(db).FindByUrlAsync(Owner, new Uri("https://example.com/a"), TestContext.Current.CancellationToken);

        found.Should().NotBeNull();
        found!.Id.Should().Be(bookmark.Id);
    }

    [Fact]
    public async Task FindPicksTheRightBookmarkAmongSeveral()
    {
        Bookmark first = Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/a"), "A", s_now);
        Bookmark second = Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/b"), "B", s_now);
        await SaveAsync(first);
        await SaveAsync(second);

        await using BookmarksDbContext db = new(_options);
        EfBookmarkRepository repository = new(db);

        (await repository.FindAsync(Owner, second.Id, TestContext.Current.CancellationToken))!.Title.Should().Be("B");
        (await repository.FindAsync(Owner, Guid.NewGuid(), TestContext.Current.CancellationToken)).Should().BeNull();
    }

    [Fact]
    public async Task FindByUrlPicksTheRightBookmarkAmongSeveral()
    {
        await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/a"), "A", s_now));
        await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/b"), "B", s_now));

        await using BookmarksDbContext db = new(_options);
        EfBookmarkRepository repository = new(db);

        (await repository.FindByUrlAsync(Owner, new Uri("https://example.com/b"), TestContext.Current.CancellationToken))!.Title.Should().Be("B");
        (await repository.FindByUrlAsync(Owner, new Uri("https://example.com/c"), TestContext.Current.CancellationToken)).Should().BeNull();
    }

    [Fact]
    public async Task TheUrlIsStoredInTheFormItsLimitMeasures()
    {
        // Review 1: the column holds the URL's escaped absolute form, the one Bookmark.MaxUrlLength measures. EF's
        // default stores Uri.ToString(), which unescapes (a%20b becomes "a b") and so differs from what was measured.
        // Review 4: the lookup matches that stored text exactly, so it's given the URL in that form, as the service
        // does with the bookmark's own URL.
        Bookmark bookmark = Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com?q=a%20b"), "A", s_now);
        await SaveAsync(bookmark);

        await using BookmarksDbContext db = new(_options);
        string stored = await db.Database.SqlQueryRaw<string>("SELECT \"Url\" AS \"Value\" FROM \"Bookmarks\"")
            .SingleAsync(TestContext.Current.CancellationToken);
        Bookmark? found = await new EfBookmarkRepository(db).FindByUrlAsync(Owner, new Uri("https://example.com/?q=a%20b"), TestContext.Current.CancellationToken);

        stored.Should().Be("https://example.com/?q=a%20b");
        found.Should().NotBeNull("the URL in its stored form is found");
    }

    [Fact]
    [Trait("Rule", "SEC-009")]
    [Trait("Rule", "SEC-019")]
    public async Task EveryReadSeesOnlyTheOwnersBookmarks()
    {
        // SEC-009: the filter is in the query, so no caller reaches another user's bookmark by its id or its URL, and
        // two users can save the same URL.
        Uri url = new("https://example.com/a");
        Bookmark mine = Bookmark.Create(Guid.CreateVersion7(s_now), Owner, url, "Mine", s_now);
        Bookmark theirs = Bookmark.Create(Guid.CreateVersion7(s_now.AddMinutes(1)), "bob", url, "Theirs", s_now.AddMinutes(1));
        await SaveAsync(mine);
        await SaveAsync(theirs);

        await using BookmarksDbContext db = new(_options);
        EfBookmarkRepository repository = new(db);

        (await repository.FindAsync(Owner, theirs.Id, TestContext.Current.CancellationToken)).Should().BeNull();
        (await repository.FindAsync("bob", theirs.Id, TestContext.Current.CancellationToken))!.OwnerId.Should().Be("bob");
        (await repository.FindByUrlAsync(Owner, url, TestContext.Current.CancellationToken))!.Id.Should().Be(mine.Id);
        (await repository.FindByUrlAsync("bob", url, TestContext.Current.CancellationToken))!.Id.Should().Be(theirs.Id);
        (await repository.ListAsync(Owner, 0, 10, TestContext.Current.CancellationToken)).Select(b => b.Id).Should().Equal(mine.Id);
        (await repository.ListAsync("carol", 0, 10, TestContext.Current.CancellationToken)).Should().BeEmpty();
    }

    [Fact]
    [Trait("Rule", "SEC-009")]
    [Trait("Rule", "SEC-019")]
    public async Task OwnerIdsThatDifferOnlyByCaseAreDifferentOwners()
    {
        // SEC-009: a user's id (the token's sub) is compared exactly, so "Alice" never reads alice's bookmarks. SQL
        // Server's default collation ignores case.
        Bookmark mine = Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/a"), "Mine", s_now);
        await SaveAsync(mine);

        await using BookmarksDbContext db = new(_options);
        EfBookmarkRepository repository = new(db);

        (await repository.FindAsync("Alice", mine.Id, TestContext.Current.CancellationToken)).Should().BeNull();
        (await repository.FindByUrlAsync("Alice", mine.Url, TestContext.Current.CancellationToken)).Should().BeNull();
        (await repository.ListAsync("Alice", 0, 10, TestContext.Current.CancellationToken)).Should().BeEmpty();
    }

    [Fact]
    public async Task UrlsThatDifferOnlyByCaseAreDifferentBookmarks()
    {
        // A URL's path and query are case-sensitive, so /A isn't a copy of /a. SQL Server's default collation ignores case.
        await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/a"), "a", s_now));

        await using BookmarksDbContext db = new(_options);
        Bookmark? found = await new EfBookmarkRepository(db).FindByUrlAsync(Owner, new Uri("https://example.com/A"), TestContext.Current.CancellationToken);

        found.Should().BeNull();
    }

    [Fact]
    public async Task TheLongestOwnerIdAndUrlSaveAndAreFound()
    {
        // SQL Server caps a nonclustered index key at 1,700 bytes, and the longest owner id and URL the domain allows
        // take 4,606 as nvarchar, so an index on both would refuse this row.
        const string Site = "https://example.com/";
        string owner = new('o', Bookmark.MaxOwnerIdLength);
        Uri url = new(Site + new string('a', Bookmark.MaxUrlLength - Site.Length));
        Bookmark bookmark = Bookmark.Create(Guid.CreateVersion7(s_now), owner, url, "Long", s_now);

        await FluentActions.Awaiting(() => SaveAsync(bookmark)).Should().NotThrowAsync();
        await using BookmarksDbContext db = new(_options);
        (await new EfBookmarkRepository(db).FindByUrlAsync(owner, url, TestContext.Current.CancellationToken))!.Id.Should().Be(bookmark.Id);
    }

    [Fact]
    public async Task ListReturnsEverySavedBookmark()
    {
        await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/a"), "A", s_now));
        await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now.AddMinutes(1)), Owner, new Uri("https://example.com/b"), "B", s_now.AddMinutes(1)));

        await using BookmarksDbContext db = new(_options);
        IReadOnlyList<Bookmark> all = await new EfBookmarkRepository(db).ListAsync(Owner, 0, 10, TestContext.Current.CancellationToken);

        all.Select(b => b.Title).Should().BeEquivalentTo("A", "B");
    }

    [Fact]
    public async Task PagesDoNotOverlapAndComeInAStableOrder()
    {
        // API-004: paging happens in the database, in a deterministic order, so no bookmark is skipped or repeated.
        for (int i = 0; i < 3; i++)
        {
            await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri($"https://example.com/{i}"), $"{i}", s_now));
        }

        await using BookmarksDbContext db = new(_options);
        EfBookmarkRepository repository = new(db);
        IReadOnlyList<Bookmark> first = await repository.ListAsync(Owner, 0, 2, TestContext.Current.CancellationToken);
        IReadOnlyList<Bookmark> second = await repository.ListAsync(Owner, 2, 2, TestContext.Current.CancellationToken);
        IReadOnlyList<Bookmark> firstAgain = await repository.ListAsync(Owner, 0, 2, TestContext.Current.CancellationToken);

        first.Should().HaveCount(2);
        second.Should().ContainSingle();
        first.Concat(second).Select(b => b.Id).Should().OnlyHaveUniqueItems();
        firstAgain.Select(b => b.Id).Should().Equal(first.Select(b => b.Id));
    }

    [Fact]
    public async Task PagesComeInCreationOrderWhateverOrderTheRowsWereSavedIn()
    {
        // Review 1 of PR 22: saved in creation order, rows came back in that order even without the OrderBy. Saved
        // out of order, only the key order puts them right.
        await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now.AddMinutes(2)), Owner, new Uri("https://example.com/c"), "C", s_now.AddMinutes(2)));
        await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now), Owner, new Uri("https://example.com/a"), "A", s_now));
        await SaveAsync(Bookmark.Create(Guid.CreateVersion7(s_now.AddMinutes(1)), Owner, new Uri("https://example.com/b"), "B", s_now.AddMinutes(1)));

        (await TitlesInPagesOfTwoAsync()).Should().Equal("A", "B", "C");
    }

    [Fact]
    public async Task PagesComeInCreationOrderWhateverOrderTheKeysSortIn()
    {
        // API-004: SQL Server compares a uniqueidentifier by its last six bytes first, which a UUID version 7 fills at
        // random, so these keys sort there in the opposite order to their creation times (api-design.md).
        await SaveAsync(CreatedWithLastBytes(s_now, 3, "A"));
        await SaveAsync(CreatedWithLastBytes(s_now.AddMinutes(1), 2, "B"));
        await SaveAsync(CreatedWithLastBytes(s_now.AddMinutes(2), 1, "C"));

        (await TitlesInPagesOfTwoAsync()).Should().Equal("A", "B", "C");
    }

    // The owner's bookmarks' titles, read two to a page, as a client following nextLink reads them.
    private async Task<IReadOnlyList<string>> TitlesInPagesOfTwoAsync()
    {
        await using BookmarksDbContext db = new(_options);
        EfBookmarkRepository repository = new(db);
        IReadOnlyList<Bookmark> first = await repository.ListAsync(Owner, 0, 2, TestContext.Current.CancellationToken);
        IReadOnlyList<Bookmark> second = await repository.ListAsync(Owner, 2, 2, TestContext.Current.CancellationToken);
        return [.. first.Concat(second).Select(b => b.Title)];
    }

    // A bookmark whose UUID version 7 id ends in six copies of the given byte, where its random bits are.
    private static Bookmark CreatedWithLastBytes(DateTimeOffset createdAt, byte last, string title)
    {
        byte[] id = Guid.CreateVersion7(createdAt).ToByteArray(bigEndian: true);
        id.AsSpan(10).Fill(last);
        return Bookmark.Create(new Guid(id, bigEndian: true), Owner, new Uri($"https://example.com/{title}"), title, createdAt);
    }

    private async Task SaveAsync(Bookmark bookmark)
    {
        await using BookmarksDbContext db = new(_options);
        await new EfBookmarkRepository(db).AddAsync(bookmark, TestContext.Current.CancellationToken);
    }
}
