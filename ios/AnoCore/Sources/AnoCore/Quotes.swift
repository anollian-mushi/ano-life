import Foundation

/// A quotation that comes with the app, so the widget works without internet.
///
/// Every one was found word for word in the public-domain text named here; see docs/FAITH.md
/// for the sources and `scripts/check-quotes.py` for the check. Add none from memory.
public struct Quote: Equatable, Sendable {
    public enum Topic: String, CaseIterable, Sendable {
        case everyday, scripture
    }

    /// What the Lock Screen shows in full.
    public static let lockScreenLength = 95

    public var text: String
    public var source: String

    /// One for each calendar day. The list is used up before any comes back.
    /// `maximumLength` leaves out quotations that do not fit a small space.
    public static func ofTheDay(_ topic: Topic, on date: Date, maximumLength: Int = .max, calendar: Calendar = .current) -> Quote {
        let list = all(topic).filter { $0.text.count <= maximumLength }
        // Counted from a fixed day in the user's calendar, so it changes at local midnight.
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? .distantPast
        let day = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        return list[((day % list.count) + list.count) % list.count]
    }

    public static func all(_ topic: Topic) -> [Quote] {
        (topic == .everyday ? everyday : scripture).map { Quote(text: $0.0, source: $0.1) }
    }

    private static let everyday: [(String, String)] = [
        ("Only that day dawns to which we are awake.", "Henry David Thoreau, Walden"),
        ("Nothing great was ever achieved without enthusiasm.", "Ralph Waldo Emerson, Circles"),
        ("Men are disturbed not by things, but by the views which they take of things.", "Epictetus, Enchiridion"),
        ("Those who are happiest are those who do the most for others.", "Booker T. Washington, Up from Slavery"),
        ("Our doubts are traitors, and make us lose the good we oft might win by fearing to attempt.", "Shakespeare, Measure for Measure"),
        ("Resolve to perform what you ought; perform without fail what you resolve.", "Benjamin Franklin, Autobiography"),
        ("Look within; within is the fountain of all good.", "Marcus Aurelius, Meditations"),
        ("The only way to have a friend is to be one.", "Ralph Waldo Emerson, Friendship"),
        ("To affect the quality of the day, that is the highest of arts.", "Henry David Thoreau, Walden"),
        ("The unexamined life is not worth living.", "Socrates, in Plato’s Apology"),
        ("How poor are they that have not patience! What wound did ever heal but by degrees?", "Shakespeare, Othello"),
        ("There is as much dignity in tilling a field as in writing a poem.", "Booker T. Washington, Up from Slavery"),
        ("Trust thyself: every heart vibrates to that iron string.", "Ralph Waldo Emerson, Self-Reliance"),
        ("Not I, not any one else can travel that road for you, you must travel it for yourself.", "Walt Whitman, Song of Myself"),
        ("Goodness is the only investment that never fails.", "Henry David Thoreau, Walden"),
        ("First keep thyself in peace, and then shalt thou be able to be a peacemaker towards others.", "Thomas à Kempis, The Imitation of Christ"),
        ("I would permit no man, no matter what his colour might be, to narrow and degrade my soul by making me hate him.", "Booker T. Washington, Up from Slavery"),
        ("Things won are done; joy’s soul lies in the doing.", "Shakespeare, Troilus and Cressida"),
        ("Things do not change; we change.", "Henry David Thoreau, Walden"),
        ("The best kind of revenge is, not to become like unto them.", "Marcus Aurelius, Meditations"),
        ("Lose no time; be always employ’d in something useful.", "Benjamin Franklin, Autobiography"),
        ("Love all, trust a few, do wrong to none.", "Shakespeare, All’s Well That Ends Well"),
        ("Without labour thou drawest not near to rest, nor without fighting comest thou to victory.", "Thomas à Kempis, The Imitation of Christ"),
        ("If you have built castles in the air, your work need not be lost; that is where they should be. Now put the foundations under them.", "Henry David Thoreau, Walden"),
        ("Nothing can bring you peace but yourself.", "Ralph Waldo Emerson, Self-Reliance"),
        ("How far that little candle throws his beams! So shines a good deed in a naughty world.", "Shakespeare, The Merchant of Venice"),
        ("There are things which are within our power, and there are things which are beyond our power.", "Epictetus, Enchiridion"),
        ("Let all your things have their places; let each part of your business have its time.", "Benjamin Franklin, Autobiography"),
        ("However mean your life is, meet it and live it.", "Henry David Thoreau, Walden"),
        ("Success is to be measured not so much by the position that one has reached in life as by the obstacles which he has overcome while trying to succeed.", "Booker T. Washington, Up from Slavery"),
    ]

    /// Douay-Rheims, a Catholic translation in the public domain. Its Psalms follow the older
    /// numbering, so the usual number is added where it differs.
    private static let scripture: [(String, String)] = [
        ("Be not overcome by evil: but overcome evil by good.", "Romans 12:21"),
        ("The Lord ruleth me: and I shall want nothing.", "Psalm 22:1 (23)"),
        ("Rejoice in the Lord always: again, I say, rejoice.", "Philippians 4:4"),
        ("Thy word is a lamp to my feet, and a light to my paths.", "Psalm 118:105 (119)"),
        ("Let all your things be done in charity.", "1 Corinthians 16:14"),
        ("Have confidence in the Lord with all thy heart, and lean not upon thy own prudence.", "Proverbs 3:5"),
        ("I can do all things in him who strengtheneth me.", "Philippians 4:13"),
        ("Blessed are the peacemakers: for they shall be called the children of God.", "Matthew 5:9"),
        ("This is the day which the Lord hath made: let us be glad and rejoice therein.", "Psalm 117:24 (118)"),
        ("And we know that to them that love God all things work together unto good.", "Romans 8:28"),
        ("The Lord is my light and my salvation, whom shall I fear?", "Psalm 26:1 (27)"),
        ("Ask, and it shall be given you: seek, and you shall find: knock, and it shall be opened to you.", "Matthew 7:7"),
        ("A mild answer breaketh wrath: but a harsh word stirreth up fury.", "Proverbs 15:1"),
        ("My grace is sufficient for thee: for power is made perfect in infirmity.", "2 Corinthians 12:9"),
        ("Fear not, for I am with thee: turn not aside, for I am thy God.", "Isaiah 41:10"),
        ("Pray without ceasing.", "1 Thessalonians 5:17"),
        ("Peace I leave with you: my peace I give unto you.", "John 14:27"),
        ("But they that hope in the Lord shall renew their strength, they shall take wings as eagles.", "Isaiah 40:31"),
        ("And as you would that men should do to you, do you also to them in like manner.", "Luke 6:31"),
        ("God is charity: and he that abideth in charity abideth in God, and God in him.", "1 John 4:16"),
        ("Be still and see that I am God.", "Psalm 45:11 (46)"),
        ("And now there remain faith, hope, and charity, these three: but the greatest of these is charity.", "1 Corinthians 13:13"),
        ("Casting all your care upon him, for he hath care of you.", "1 Peter 5:7"),
        ("The heavens shew forth the glory of God, and the firmament declareth the work of his hands.", "Psalm 18:2 (19)"),
        ("You are the light of the world. A city seated on a mountain cannot be hid.", "Matthew 5:14"),
        ("All things have their season, and in their times all things pass under heaven.", "Ecclesiastes 3:1"),
    ]
}
