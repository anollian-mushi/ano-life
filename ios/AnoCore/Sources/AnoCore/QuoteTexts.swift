/// The quotations of `Quote`, one on each line, followed by where they come from.
///
/// Copied by script from the texts listed in `scripts/quote-sources.json`, never typed from memory.
/// `scripts/check-quotes.py` compares every one with its source.
enum QuoteTexts {
    /// Philosophers, theologians, leaders and writers.
    static let everyday = """
    It is heaven upon earth, to have a man’s mind move in charity, rest in providence, and turn upon the poles of truth.|Francis Bacon, Essays
    I had rather feel contrition than be skilful in the definition thereof.|Thomas à Kempis, The Imitation of Christ
    You can be unconquerable if you enter into no combat in which it is not in your own power to conquer.|Epictetus, Enchiridion
    What, in the name of heaven, is more to be desired than wisdom?|Cicero, On Duties
    He is the happy man that is the master of himself, and triumphs over the fear of death.|Seneca, Morals
    For Thou madest us for Thyself, and our heart is restless, until it repose in Thee.|St Augustine, Confessions
    Let all your things have their places; let each part of your business have its time.|Benjamin Franklin, Autobiography
    States are as the men are; they grow out of human characters.|Plato, The Republic
    God alone is eternal and incomprehensible, filling all things, the solace of the soul, and the true joy of the heart.|Thomas à Kempis, The Imitation of Christ
    The fault, dear Brutus, is not in our stars, but in ourselves, that we are underlings.|Shakespeare, Julius Caesar
    Work, culture, liberty,—all these we need, not singly but together.|W. E. B. Du Bois, The Souls of Black Folk
    You can’t connect the dots looking forward; you can only connect them looking backwards.|Steve Jobs, Stanford, 2005
    Men are made one for another: either then teach them better, or bear with them.|Marcus Aurelius, Meditations
    Courage is almost a contradiction in terms. It means a strong desire to live taking the form of a readiness to die.|G. K. Chesterton, Orthodoxy
    Divided we are weak; united, Africa could become one of the greatest forces for good in the world.|Kwame Nkrumah, I Speak of Freedom
    He doth much who loveth much. He doth much who doth well.|Thomas à Kempis, The Imitation of Christ
    This above all: to thine own self be true; and it must follow, as the night the day, thou canst not then be false to any man.|Shakespeare, Hamlet
    The mind requires not like an earthen vessel to be filled up; convenient fuel and aliment only will inflame it with a desire of knowledge and ardent love of truth.|Plutarch, Morals
    I know of no more encouraging fact than the unquestionable ability of man to elevate his life by a conscious endeavor.|Henry David Thoreau, Walden
    Don’t let the noise of others’ opinions drown out your own inner voice.|Steve Jobs, Stanford, 2005
    Patience serves us against insults precisely as clothes do against the cold.|Leonardo da Vinci, Notebooks
    Men did not love Rome because she was great. She was great because they had loved her.|G. K. Chesterton, Orthodoxy
    When we see men of worth, we should think of equalling them.|Confucius, Analects
    We know what we are, but know not what we may be.|Shakespeare, Hamlet
    What I must do is all that concerns me, not what the people think.|Ralph Waldo Emerson, Self-Reliance
    If a man does not keep pace with his companions, perhaps it is because he hears a different drummer. Let him step to the music which he hears, however measured or far away.|Henry David Thoreau, Walden
    The heaviness of being successful was replaced by the lightness of being a beginner again, less sure about everything.|Steve Jobs, Stanford, 2005
    Tell no lies. Expose lies whenever they are told.|Amílcar Cabral, 1965
    Virtue is not given by money, but that from virtue comes money and every other good of man.|Socrates, in Plato’s Apology
    The confidence in another man’s virtue is no light evidence of a man’s own, and God willingly favours such a confidence.|Michel de Montaigne, Essays
    Demand not that events should happen as you wish; but wish them to happen as they do happen, and you will go on well.|Epictetus, Enchiridion
    High place without virtue is an evil, not a good.|Boethius, The Consolation of Philosophy
    It is virtue, virtue, which both creates and preserves friendship.|Cicero, On Friendship
    Africa will write its own history and in both north and south it will be a history of glory and dignity.|Patrice Lumumba, last letter to his wife
    No nation has the right to make decisions for another nation; no people for another people.|Julius Nyerere, 1968
    Great men cultivate love, and that only little men cherish a spirit of hatred.|Booker T. Washington, Up from Slavery
    In the morning purpose, in the evening discuss the manner, what thou hast been this day, in word, work, and thought.|Marcus Aurelius, Meditations
    Your children are not your children. They are the sons and daughters of Life’s longing for itself.|Kahlil Gibran, The Prophet
    However mean your life is, meet it and live it.|Henry David Thoreau, Walden
    Speak not but what may benefit others or yourself; avoid trifling conversation.|Benjamin Franklin, Autobiography
    One word of sense is better, which if a man hears, he becomes quiet.|The Dhammapada
    He who careth for neither praises nor reproaches hath great tranquillity of heart.|Thomas à Kempis, The Imitation of Christ
    To climb steep hills requires slow pace at first.|Shakespeare, Henry VIII
    Not as though thou hadst thousands of years to live. Death hangs over thee: whilst yet thou livest, whilst thou mayest, be good.|Marcus Aurelius, Meditations
    What then is time? If no one asks me, I know: if I wish to explain it to one that asketh, I know not.|St Augustine, Confessions
    Calamity is the occasion of virtue, and a spur to a great mind.|Seneca, Morals
    A friend is a person with whom I may be sincere.|Ralph Waldo Emerson, Friendship
    A disorder of the mind is very like a disease of the body.|Cicero, Tusculan Disputations
    A house divided against itself cannot stand.|Abraham Lincoln, 1858
    Cowards die many times before their deaths; the valiant never taste of death but once.|Shakespeare, Julius Caesar
    Man cannot commit a sin so great as to exhaust the infinite love of God.|Fyodor Dostoevsky, The Brothers Karamazov
    Knowledge which is acquired under compulsion obtains no hold on the mind.|Plato, The Republic
    Occasions do not make a man frail, but show of what temper he is.|Thomas à Kempis, The Imitation of Christ
    Much of what I stumbled into by following my curiosity and intuition turned out to be priceless later on.|Steve Jobs, Stanford, 2005
    Be not disturbed at trifles, or at accidents common or unavoidable.|Benjamin Franklin, Autobiography
    If it be not fitting, do it not. If it be not true, speak it not.|Marcus Aurelius, Meditations
    Some are born great, some achieve greatness, and some have greatness thrust upon ’em.|Shakespeare, Twelfth Night
    Only that day dawns to which we are awake.|Henry David Thoreau, Walden
    The beginning is the most important part of any work.|Plato, The Republic
    It is an eminent mark of wisdom for a man to be always like himself.|Seneca, Morals
    I’m convinced that the only thing that kept me going was that I loved what I did.|Steve Jobs, Stanford, 2005
    We have all characters to form, which is a work of time.|St John Henry Newman, Sermons
    Freedom from effort in the present merely means that there has been stored up effort in the past.|Theodore Roosevelt, The Strenuous Life
    The better part of valour is discretion.|Shakespeare, Henry IV, Part 1
    Work is love made visible.|Kahlil Gibran, The Prophet
    Wisdom is the greatest good of the soul.|St Thomas Aquinas, Summa Theologica
    No greater curse in life can be found than knavery that wears the mask of wisdom.|Cicero, On Duties
    The sun shall never set on so glorious a human achievement!|Nelson Mandela, Inauguration, 1994
    Angels can fly because they can take themselves lightly.|G. K. Chesterton, Orthodoxy
    Such as thy thoughts and ordinary cogitations are, such will thy mind be in time.|Marcus Aurelius, Meditations
    What’s past is prologue.|Shakespeare, The Tempest
    Your joy is your sorrow unmasked.|Kahlil Gibran, The Prophet
    Wisdom which a wise man tries to pass on to someone always sounds like foolishness.|Hermann Hesse, Siddhartha
    Every man in his lifetime needs to thank his faults.|Ralph Waldo Emerson, Compensation
    Jesus hath many lovers of His heavenly kingdom, but few bearers of His Cross.|Thomas à Kempis, The Imitation of Christ
    Lose no time; be always employ’d in something useful.|Benjamin Franklin, Autobiography
    To affect the quality of the day, that is the highest of arts.|Henry David Thoreau, Walden
    No legacy is so rich as honesty.|Shakespeare, All’s Well That Ends Well
    Your pain is the breaking of the shell that encloses your understanding.|Kahlil Gibran, The Prophet
    Nothing ever comes to me, that is worth having, except as the result of hard work.|Booker T. Washington, Up from Slavery
    Life is long enough to carry out the most important projects.|Seneca, On the Shortness of Life
    When I walk along with two others, they may serve me as my teachers.|Confucius, Analects
    Let a man overcome anger by love, let him overcome evil by good; let him overcome the greedy by liberality, the liar by truth!|The Dhammapada
    The last proceeding of reason is to recognise that there is an infinity of things which are beyond it.|Blaise Pascal, Pensées
    How poor are they that have not patience! What wound did ever heal but by degrees?|Shakespeare, Othello
    You pray in your distress and in your need; would that you might pray also in the fullness of your joy and in your days of abundance.|Kahlil Gibran, The Prophet
    If today were the last day of my life, would I want to do what I am about to do today?|Steve Jobs, Stanford, 2005
    Use no hurtful deceit; think innocently and justly, and, if you speak, speak accordingly.|Benjamin Franklin, Autobiography
    What you do not want done to yourself, do not do to others.|Confucius, Analects
    God is my light, my mind, my visual organ’s site.|Rumi, The Mesnevi
    Nothing inspires love, nothing conciliates affection, like virtue.|Cicero, On Friendship
    It is never too late to give up our prejudices.|Henry David Thoreau, Walden
    Man is but a reed, the most feeble thing in nature; but he is a thinking reed.|Blaise Pascal, Pensées
    You have to trust that the dots will somehow connect in your future.|Steve Jobs, Stanford, 2005
    Love is repaid by love alone.|St Thérèse of Lisieux, The Story of a Soul
    The very beginning of wisdom makes life easy to us.|Seneca, Morals
    They who know the truth are not equal to those who love it, and they who love it are not equal to those who delight in it.|Confucius, Analects
    Hope means hoping when things are hopeless, or it is no virtue at all.|G. K. Chesterton, Heretics
    We may be bold enough to invent the future.|Thomas Sankara, United Nations, 1984
    Without labour thou drawest not near to rest, nor without fighting comest thou to victory.|Thomas à Kempis, The Imitation of Christ
    A divine person is the prophecy of the mind; a friend is the hope of the heart.|Ralph Waldo Emerson, Character
    True charity consists in bearing all our neighbours’ defects—not being surprised at their weakness, but edified at their smallest virtues.|St Thérèse of Lisieux, The Story of a Soul
    Stay Hungry. Stay Foolish.|Whole Earth Catalog, quoted by Steve Jobs
    Let us have faith that right makes might, and in that faith let us to the end dare to do our duty as we understand it.|Abraham Lincoln, Cooper Institute
    He who stands on his tiptoes does not stand firm.|Lao Tzu, Tao Teh King
    An exact government of the tongue is a strong evidence of a good mind.|Plutarch, Morals
    There is no better remedy, then, than patience and denial of self, and an abiding in the will of God.|Thomas à Kempis, The Imitation of Christ
    Do the thing, and you shall have the Power.|Ralph Waldo Emerson, Compensation
    We know truth, not only by the reason, but also by the heart.|Blaise Pascal, Pensées
    Age imprints more wrinkles in the mind than it does on the face.|Michel de Montaigne, Essays
    Praise is the reflection of virtue.|Francis Bacon, Essays
    When love for God is lighted in the human heart, It fiercely burns.|Rumi, The Mesnevi
    The mind commands the body, and it obeys instantly; the mind commands itself, and is resisted.|St Augustine, Confessions
    Man proposeth, but God disposeth.|Thomas à Kempis, The Imitation of Christ
    He who is satisfied with his lot is rich.|Lao Tzu, Tao Teh King
    The unexamined life is not worth living.|Socrates, in Plato’s Apology
    A man is rich in proportion to the number of things which he can afford to let alone.|Henry David Thoreau, Walden
    Better three hours too soon than a minute too late.|Shakespeare, The Merry Wives of Windsor
    The test of all happiness is gratitude.|G. K. Chesterton, Orthodoxy
    Never mind the ridicule, never mind the defeat; up again, old heart!|Ralph Waldo Emerson, Experience
    Put thy whole trust in God and let Him be thy fear and thy love, He will answer for thee Himself, and will do for thee what is best.|Thomas à Kempis, The Imitation of Christ
    To go beyond is as wrong as to fall short.|Confucius, Analects
    Remember that you are an actor in a drama of such sort as the Author chooses.|Epictetus, Enchiridion
    Charity, which is the love of God, is called the root of the virtues.|St Thomas Aquinas, Summa Theologica
    Let this be thy only joy, and thy only comfort, from one sociable kind action without intermission to pass unto another, God being ever in thy mind.|Marcus Aurelius, Meditations
    The health of the soul is nothing but righteousness, and vice is its sickness.|Boethius, The Consolation of Philosophy
    And in the sweetness of friendship let there be laughter, and sharing of pleasures.|Kahlil Gibran, The Prophet
    The joy of the upright is from God and in God, and their joy is in the truth.|Thomas à Kempis, The Imitation of Christ
    What the superior man seeks, is in himself. What the mean man seeks, is in others.|Confucius, Analects
    There are things which are within our power, and there are things which are beyond our power.|Epictetus, Enchiridion
    He that would live happily, must neither trust to good fortune nor submit to bad: he must stand upon his guard against all assaults; he must stick to himself.|Seneca, Morals
    I can think. I can wait. I can fast.|Hermann Hesse, Siddhartha
    My crown is in my heart, not on my head.|Shakespeare, Henry VI, Part 3
    If souls please thee, be they loved in God.|St Augustine, Confessions
    All therefore is vanity, save to love God and to serve Him only.|Thomas à Kempis, The Imitation of Christ
    Have the courage to follow your heart and intuition.|Steve Jobs, Stanford, 2005
    What are afflictions to thee, if they touch neither thy body nor thy soul?|Plutarch, Morals
    What is more restful than a mind at peace, and what more toilsome than anger?|Seneca, On Anger
    He knows nothing, and thinks that he knows; I neither know nor think that I know.|Socrates, in Plato’s Apology
    Sweet are the uses of adversity, which, like the toad, ugly and venomous, wears yet a precious jewel in his head.|Shakespeare, As You Like It
    Great is the power of memory, a fearful thing, O my God, a deep and boundless manifoldness.|St Augustine, Confessions
    Endeavour to be patient in bearing with other men’s faults and infirmities whatsoever they be, for thou thyself also hast many things which have need to be borne with by others.|Thomas à Kempis, The Imitation of Christ
    And ever has it been that love knows not its own depth until the hour of separation.|Kahlil Gibran, The Prophet
    I believe in God, who made of one blood all nations that on earth do dwell.|W. E. B. Du Bois, Darkwater
    I believe that any man’s life will be filled with constant, unexpected encouragements of this kind if he makes up his mind to do his level best each day of his life.|Booker T. Washington, Up from Slavery
    No evil can happen to the good man either in life or death.|Socrates, in Plato’s Apology
    The greatest thing in the world is for a man to know that he is his own.|Michel de Montaigne, Essays
    There is no such thing on earth as an uninteresting subject; the only thing that can exist is an uninterested person.|G. K. Chesterton, Heretics
    We refuse simple survival.|Thomas Sankara, United Nations, 1984
    There is but one thing to be done here below: to love Jesus, and to save souls for Him that He may be more loved.|St Thérèse of Lisieux, The Story of a Soul
    As a day well spent procures a happy sleep, so a life well employed procures a happy death.|Leonardo da Vinci, Notebooks
    Though we travel the world over to find the beautiful, we must carry it with us, or we find it not.|Ralph Waldo Emerson, Art
    How many a man has dated a new era in his life from the reading of a book.|Henry David Thoreau, Walden
    When you have faults, do not fear to abandon them.|Confucius, Analects
    Tradition means giving votes to the most obscure of all classes, our ancestors.|G. K. Chesterton, Orthodoxy
    Men are disturbed not by things, but by the views which they take of things.|Epictetus, Enchiridion
    The quality of mercy is not strain’d, it droppeth as the gentle rain from heaven upon the place beneath. It is twice blest, it blesseth him that gives and him that takes.|Shakespeare, The Merchant of Venice
    A happy lot and portion is, good inclinations of the soul, good desires, good actions.|Marcus Aurelius, Meditations
    Insist on yourself; never imitate.|Ralph Waldo Emerson, Self-Reliance
    The greatest difficulty is often in their own mind.|Francis Bacon, Essays
    Learn from life, learn from our people, learn from books, learn from the experience of others. Never stop learning.|Amílcar Cabral, 1965
    The madman is not the man who has lost his reason.|G. K. Chesterton, Orthodoxy
    Remembering that you are going to die is the best way I know to avoid the trap of thinking you have something to lose.|Steve Jobs, Stanford, 2005
    It is God who makes us happy, who is the true riches of minds.|St Augustine, The City of God
    Learning without thought is labour lost; thought without learning is perilous.|Confucius, Analects
    He who knoweth things as they are and not as they are said or seem to be, he truly is wise, and is taught of God more than of men.|Thomas à Kempis, The Imitation of Christ
    If we do not love God, it is because we have not wished to love Him, tried to love Him, prayed to love Him.|St John Henry Newman, Sermons
    When you work with love you bind yourself to yourself, and to one another, and to God.|Kahlil Gibran, The Prophet
    I am large, I contain multitudes.|Walt Whitman, Song of Myself
    Your work is going to fill a large part of your life, and the only way to be truly satisfied is to do what you believe is great work. And the only way to do great work is to love what you do.|Steve Jobs, Stanford, 2005
    Thou wert within, and I abroad, and there I searched for Thee.|St Augustine, Confessions
    Things won are done; joy’s soul lies in the doing.|Shakespeare, Troilus and Cressida
    To give and to lose, is nothing; but to lose and to give still, is the part of a great mind.|Seneca, Morals
    Is it not pleasant to learn with a constant perseverance and application?|Confucius, Analects
    In Tanzania, it was more than one hundred tribal units which lost their freedom; it was one nation that regained it.|Julius Nyerere, Stability and Change in Africa
    Do you feel no shame in delivering up your own mind to any reviler, to be disconcerted and confounded?|Epictetus, Enchiridion
    I have discovered that all the unhappiness of men arises from one single fact, that they cannot stay quietly in their own chamber.|Blaise Pascal, Pensées
    We are not enemies, but friends.|Abraham Lincoln, First Inaugural Address
    Mask no difficulties, mistakes, failures. Claim no easy victories.|Amílcar Cabral, 1965
    Subdue such a soul with mercy, show it love, and it will curse its past, for there are many good impulses in it.|Fyodor Dostoevsky, The Brothers Karamazov
    Thou art none the holier if thou art praised, nor the viler if thou art reproached.|Thomas à Kempis, The Imitation of Christ
    I exist as I am, that is enough.|Walt Whitman, Song of Myself
    The great man is he who in the midst of the crowd keeps with perfect sweetness the independence of solitude.|Ralph Waldo Emerson, Self-Reliance
    We cannot but desire truth and happiness, and are incapable of certainty or happiness.|Blaise Pascal, Pensées
    If a door is shut, attempts should be made to open it; if it is ajar, it should be pushed until it is wide open.|Julius Nyerere, Stability and Change in Africa
    Our doubts are traitors, and make us lose the good we oft might win by fearing to attempt.|Shakespeare, Measure for Measure
    With me prayer is an uplifting of the heart; a glance towards heaven; a cry of gratitude and love, uttered equally in sorrow and in joy.|St Thérèse of Lisieux, The Story of a Soul
    Goodness is the only investment that never fails.|Henry David Thoreau, Walden
    The moment you love anything the world becomes your foe.|G. K. Chesterton, Heretics
    The only reward of virtue is virtue.|Ralph Waldo Emerson, Friendship
    Justice without might is helpless; might without justice is tyrannical.|Blaise Pascal, Pensées
    The day will come when history will speak.|Patrice Lumumba, last letter to his wife
    Where the mind is without fear and the head is held high.|Rabindranath Tagore, Gitanjali
    I will seek out a means of getting to Heaven by a little way—very short and very straight, a little way that is wholly new.|St Thérèse of Lisieux, The Story of a Soul
    The deeper that sorrow carves into your being, the more joy you can contain.|Kahlil Gibran, The Prophet
    Every struggle is a victory.|Helen Keller, The Story of My Life
    Love is a great thing, a good above all others, which alone maketh every heavy burden light.|Thomas à Kempis, The Imitation of Christ
    It is a point of wisdom to be silent when occasion requires, and better than to speak, though never so well.|Plutarch, Morals
    A man who is good for anything ought not to calculate the chance of living or dying; he ought only to consider whether in doing anything he is doing right or wrong—acting the part of a good man or of a bad.|Socrates, in Plato’s Apology
    Things do not change; we change.|Henry David Thoreau, Walden
    It is love alone which gives life to its members.|St Thérèse of Lisieux, The Story of a Soul
    When the soul and the body are united, then nature orders the soul to rule and govern, and the body to obey and serve.|Plato, Phaedo
    Knowledge is happiness, because to have knowledge—broad, deep knowledge—is to know true ends from false, and lofty things from low.|Helen Keller, The Story of My Life
    I am not concerned that I have no place, I am concerned how I may fit myself for one.|Confucius, Analects
    Too late loved I Thee, O Thou Beauty of ancient days, yet ever new! too late I loved Thee!|St Augustine, Confessions
    If one man conquer in battle a thousand times thousand men, and if another conquer himself, he is the greatest of conquerors.|The Dhammapada
    The more humble a man is in himself, and the more obedient towards God, the wiser will he be in all things, and the more shall his soul be at peace.|Thomas à Kempis, The Imitation of Christ
    If you haven’t found it yet, keep looking — and don’t settle.|Steve Jobs, Stanford, 2005
    Look within; within is the fountain of all good.|Marcus Aurelius, Meditations
    Sickness is an impediment to the body, but not to the will unless itself pleases.|Epictetus, Enchiridion
    Our happiness as well as duty lies in not going beyond our measure—in being contented with what we are—with what God makes us.|St John Henry Newman, Sermons
    As if you could kill time without injuring eternity.|Henry David Thoreau, Walden
    Let us pray for a good mind, which is a wish to no man’s injury.|Seneca, Morals
    We must act now. Tomorrow may be too late and the opportunity will have passed.|Kwame Nkrumah, I Speak of Freedom
    Your time is limited, so don’t waste it living someone else’s life.|Steve Jobs, Stanford, 2005
    Let there be spaces in your togetherness.|Kahlil Gibran, The Prophet
    I early accustomed myself to look for the hand of God in the minutest occurrence, and to learn from it a lesson of morality and religion.|Olaudah Equiano, Narrative
    I prefer to be true to myself, even at the hazard of incurring the ridicule of others, rather than to be false, and incur my own abhorrence.|Frederick Douglass, Narrative
    The time for the healing of the wounds has come.|Nelson Mandela, Inauguration, 1994
    A man would apply himself to wisdom, because it settles him in a perfect tranquillity of mind.|Seneca, Morals
    I have begun everything with the idea that I could succeed.|Booker T. Washington, Up from Slavery
    I have always thought that one man of tolerable abilities may work great changes, and accomplish great affairs among mankind.|Benjamin Franklin, Autobiography
    If a man take no thought about what is distant, he will find sorrow near at hand.|Confucius, Analects
    He who kills the truth is a murderer.|Plato, The Republic
    For hatred does not cease by hatred at any time: hatred ceases by love, this is an old rule.|The Dhammapada
    One must still have chaos in one, to give birth to a dancing star.|Friedrich Nietzsche, Thus Spake Zarathustra
    Our remedies oft in ourselves do lie, which we ascribe to heaven.|Shakespeare, All’s Well That Ends Well
    All difficult things in the world are sure to arise from a previous state in which they were easy, and all great things from one in which they were small.|Lao Tzu, Tao Teh King
    With malice toward none; with charity for all; with firmness in the right, as God gives us to see the right,—let us strive on to finish the work we are in.|Abraham Lincoln, Second Inaugural Address
    The superior man is modest in his speech, but exceeds in his actions.|Confucius, Analects
    The heart has its reasons, which reason does not know.|Blaise Pascal, Pensées
    You’ve got to find what you love.|Steve Jobs, Stanford, 2005
    Far better it is to dare mighty things, to win glorious triumphs, even though checkered by failure.|Theodore Roosevelt, The Strenuous Life
    The best kind of revenge is, not to become like unto them.|Marcus Aurelius, Meditations
    Let death and exile, and all other things which appear terrible, be daily before your eyes.|Epictetus, Enchiridion
    Grace does not destroy nature but perfects it.|St Thomas Aquinas, Summa Theologica
    He who overcomes others is strong; he who overcomes himself is mighty.|Lao Tzu, Tao Teh King
    There is no position so sacred, no place so secret, that it is without temptations and adversities.|Thomas à Kempis, The Imitation of Christ
    Assistance given to the weak makes the one who gives it strong.|Booker T. Washington, Up from Slavery
    The peace of body and soul is the well-ordered and harmonious life and health of the living creature.|St Augustine, The City of God
    The cautious seldom err.|Confucius, Analects
    Upon every accident, remember to turn toward yourself and inquire what faculty you have for its use.|Epictetus, Enchiridion
    When we really love others, we rejoice at their happiness, and we make every sacrifice to procure it.|St Thérèse of Lisieux, The Story of a Soul
    The journey of a thousand li commenced with a single step.|Lao Tzu, Tao Teh King
    Without care and diligence thou shalt never get virtue.|Thomas à Kempis, The Imitation of Christ
    Love all, trust a few, do wrong to none.|Shakespeare, All’s Well That Ends Well
    Become what thou art!|Friedrich Nietzsche, Thus Spake Zarathustra
    Eat not to dullness; drink not to elevation.|Benjamin Franklin, Autobiography
    There is a tide in the affairs of every people when the moment strikes for political action.|Kwame Nkrumah, I Speak of Freedom
    My vocation is love.|St Thérèse of Lisieux, The Story of a Soul
    He who knows other men is discerning; he who knows himself is intelligent.|Lao Tzu, Tao Teh King
    The humble man having received reproach, is yet in sufficient peace, because he resteth on God and not on the world.|Thomas à Kempis, The Imitation of Christ
    There is nothing either good or bad but thinking makes it so.|Shakespeare, Hamlet
    Minds are not conquered by force, but by love and high-mindedness.|Baruch Spinoza, Ethics
    Trust thyself: every heart vibrates to that iron string.|Ralph Waldo Emerson, Self-Reliance
    Beauty of style and harmony and grace and good rhythm depend on simplicity.|Plato, The Republic
    He who fights with monsters should be careful lest he thereby become a monster.|Friedrich Nietzsche, Beyond Good and Evil
    He who lightly promises is sure to keep but little faith.|Lao Tzu, Tao Teh King
    Without dignity there is no freedom, without justice there is no dignity and without independence there are no free men.|Patrice Lumumba, last letter to his wife
    He who wishes to be rich in a day will be hanged in a year.|Leonardo da Vinci, Notebooks
    There is a tide in the affairs of men, which, taken at the flood, leads on to fortune.|Shakespeare, Julius Caesar
    If you have built castles in the air, your work need not be lost; that is where they should be. Now put the foundations under them.|Henry David Thoreau, Walden
    On some occasions, it requires more courage to live than to die.|Seneca, Morals
    Nothing great was ever achieved without enthusiasm.|Ralph Waldo Emerson, Circles
    There is no health of the soul, no hope of eternal life, save in the Cross.|Thomas à Kempis, The Imitation of Christ
    To be a poor man is hard, but to be a poor race in a land of dollars is the very bottom of hardships.|W. E. B. Du Bois, The Souls of Black Folk
    An adventure is, by its nature, a thing that comes to us.|G. K. Chesterton, Heretics
    Men go abroad to admire the heights of mountains, the mighty billows of the sea, the broad tides of rivers, the compass of the ocean, and the circuits of the stars, and pass themselves by.|St Augustine, Confessions
    From that moment, I understood the pathway from slavery to freedom.|Frederick Douglass, Narrative
    The whole world’s but a frame, and wisdom is its soul.|Rumi, The Mesnevi
    By doing just actions we come to be just.|Aristotle, Ethics
    Have we not counted independence in the category of happiness, and agreed that God is absolute happiness?|Boethius, The Consolation of Philosophy
    He who knows only his own side of the case, knows little of that.|John Stuart Mill, On Liberty
    Thou hast made me endless, such is thy pleasure.|Rabindranath Tagore, Gitanjali
    The second best form of virtue is to be willing and able to take advice.|Seneca, On Benefits
    I have learned that success is to be measured not so much by the position that one has reached in life as by the obstacles which he has overcome while trying to succeed.|Booker T. Washington, Up from Slavery
    We know it well that none of us acting alone can achieve success.|Nelson Mandela, Inauguration, 1994
    We have awakened. We will not sleep anymore.|Kwame Nkrumah, Independence of Ghana, 1957
    After winter cometh summer, after night returneth day, after the tempest a great calm.|Thomas à Kempis, The Imitation of Christ
    It is a main lesson of wisdom to know your own from another’s.|Ralph Waldo Emerson, Experience
    As the body is maintained by repletion and evacuation, so is the mind by employment and relaxation.|Plutarch, Morals
    The direction in which education starts a man, will determine his future life.|Plato, The Republic
    I try to make the light in others’ eyes my sun, the music in others’ ears my symphony, the smile on others’ lips my happiness.|Helen Keller, The Story of My Life
    The body is borne by its gravity, as the spirit by love, whithersoever it is borne.|St Augustine, The City of God
    No virtue assists itself with falsehood; truth is never matter of error.|Michel de Montaigne, Essays
    O how great peace and quiet should he possess, who would cast off all vain care, and think only of healthful and divine things, and build his whole hope upon God!|Thomas à Kempis, The Imitation of Christ
    Our life is frittered away by detail.|Henry David Thoreau, Walden
    We do not have a very short time assigned to us, but we lose a great deal of it.|Seneca, On the Shortness of Life
    Nothing can bring you peace but yourself.|Ralph Waldo Emerson, Self-Reliance
    Literature is my Utopia. Here I am not disfranchised.|Helen Keller, The Story of My Life
    Cast down your bucket where you are.|Booker T. Washington, Up from Slavery
    We make our friends; we make our enemies; but God makes our next-door neighbour.|G. K. Chesterton, Heretics
    Seek the Lord, and your soul shall live.|St Augustine, Confessions
    I wished to live deliberately, to front only the essential facts of life, and see if I could not learn what it had to teach.|Henry David Thoreau, Walden
    No condition can be so wretched that an impartial mind can find no compensations in it.|Seneca, On Peace of Mind
    First keep thyself in peace, and then shalt thou be able to be a peacemaker towards others.|Thomas à Kempis, The Imitation of Christ
    Not I, not any one else can travel that road for you, you must travel it for yourself.|Walt Whitman, Song of Myself
    It is not one day or a short time that makes a man blessed and happy.|Aristotle, Ethics
    There is enough light for those who only desire to see, and enough obscurity for those who have a contrary disposition.|Blaise Pascal, Pensées
    Whoso would be a man, must be a nonconformist.|Ralph Waldo Emerson, Self-Reliance
    Rather than love, than money, than fame, give me truth.|Henry David Thoreau, Walden
    Patience with the weakness of the Weak and the strength of the Strong.|W. E. B. Du Bois, Darkwater
    To go to the world below having one’s soul full of injustice is the last and worst of all evils.|Plato, Gorgias
    All that we are is the result of what we have thought: it is founded on our thoughts, it is made up of our thoughts.|The Dhammapada
    It is such joy to think that for each pain cheerfully borne we shall love God more through eternity.|St Thérèse of Lisieux, The Story of a Soul
    His body, it is true, is his master’s, but his mind is his own.|Seneca, Morals
    To be great is to be misunderstood.|Ralph Waldo Emerson, Self-Reliance
    Nor is it the body alone that must be supported, but the intellect and soul much more.|Cicero, On Old Age
    I sit with Shakespeare and he winces not.|W. E. B. Du Bois, The Souls of Black Folk
    I wish to preach, not the doctrine of ignoble ease, but the doctrine of the strenuous life, the life of toil and effort, of labor and strife.|Theodore Roosevelt, The Strenuous Life
    How far that little candle throws his beams! So shines a good deed in a naughty world.|Shakespeare, The Merchant of Venice
    Virtue is not left to stand alone. He who practises it will have neighbors.|Confucius, Analects
    In God’s eternity is its life; in God’s truth its light; in God’s goodness its joy.|St Augustine, The City of God
    The mind is strong enough to bear those evils for which it is prepared.|Seneca, Dialogues
    That government of the people, by the people, and for the people, shall not perish from the earth.|Abraham Lincoln, Gettysburg Address
    The only way to have a friend is to be one.|Ralph Waldo Emerson, Friendship
    Resolve to perform what you ought; perform without fail what you resolve.|Benjamin Franklin, Autobiography
    The mind of a wise man is always free from every kind of disorder.|Cicero, Tusculan Disputations
    To see what is right and not to do it is want of courage.|Confucius, Analects
    Whatsoever is expedient unto thee, O World, is expedient unto me.|Marcus Aurelius, Meditations
    There is nothing that we can properly call our own but our time.|Seneca, Morals
    Deliberation’s ever wisdom’s truest friend; Two heads than one are better,—lead to safer end.|Rumi, The Mesnevi
    If one advances confidently in the direction of his dreams, and endeavors to live the life which he has imagined, he will meet with a success unexpected in common hours.|Henry David Thoreau, Walden
    If you would improve, be content to be thought foolish and dull with regard to externals.|Epictetus, Enchiridion
    Let there be work, bread, water and salt for all.|Nelson Mandela, Inauguration, 1994
    All our dignity consists, then, in thought.|Blaise Pascal, Pensées
    We are such stuff as dreams are made on, and our little life is rounded with a sleep.|Shakespeare, The Tempest
    Walls and castles may be mined and battered, but there is no art or engine that can subvert a steady mind.|Seneca, Morals
    Leadership does not mean domination.|Haile Selassie, on leadership
    The mind’s highest good is the knowledge of God, and the mind’s highest virtue is to know God.|Baruch Spinoza, Ethics
    The peace of the celestial city is the perfectly ordered and harmonious enjoyment of God, and of one another in God.|St Augustine, The City of God
    I have cherished the ideal of a democratic and free society in which all persons live together in harmony and with equal opportunities.|Nelson Mandela, Rivonia trial, 1964
    God is the only reason for loving one’s enemy.|St Thomas Aquinas, Summa Theologica
    Let us endeavour, then, to think well; this is the principle of morality.|Blaise Pascal, Pensées
    Human felicity is lodged in the soul, not in the flesh.|Seneca, Morals
    Human felicity is produc’d not so much by great pieces of good fortune that seldom happen, as by little advantages that occur every day.|Benjamin Franklin, Autobiography
    Leaders are people, who raise the standards by which they judge themselves and by which they are willing to be judged.|Haile Selassie, on leadership
    I believe in the Prince of Peace.|W. E. B. Du Bois, Darkwater
    You have seen how a man was made a slave; you shall see how a slave was made a man.|Frederick Douglass, Narrative
    Charity means pardoning what is unpardonable, or it is no virtue at all.|G. K. Chesterton, Heretics
    One can always do more.|Amílcar Cabral, 1965
    I also declare that happiness is impossible without virtue.|Seneca, On Benefits
    Imitate Jesus and Socrates.|Benjamin Franklin, Autobiography
    We understand it still that there is no easy road to freedom.|Nelson Mandela, Inauguration, 1994
    Herein lies the tragedy of the age: not that men are poor,—all men know something of poverty; not that men are wicked,—who is good? not that men are ignorant,—what is Truth? Nay, but that men know so little of men.|W. E. B. Du Bois, The Souls of Black Folk
    I have found that, to make a contented slave, it is necessary to make a thoughtless one.|Frederick Douglass, Narrative
    As rain breaks through an ill-thatched house, passion will break through an unreflecting mind.|The Dhammapada
    Your friend is your needs answered. He is your field which you sow with love and reap with thanksgiving.|Kahlil Gibran, The Prophet
    That cannot be a great mind which is disturbed by injury.|Seneca, On Anger
    Imagination, devotion, perseverance, together with divine grace, will assure your success.|Haile Selassie, 1948
    A leaf of grass is no less than the journey work of the stars.|Walt Whitman, Song of Myself
    It is hard to fail, but it is worse never to have tried to succeed.|Theodore Roosevelt, The Strenuous Life
    All his desires are absorbed in the love of wisdom, which is the love of truth.|Plato, The Republic
    I believe in Liberty for all men: the space to stretch their arms and their souls, the right to breathe and the right to vote, the freedom to choose their friends.|W. E. B. Du Bois, Darkwater
    Let there be justice for all. Let there be peace for all.|Nelson Mandela, Inauguration, 1994
    Whatever we do, let us be sure always to keep a grateful mind.|Seneca, Morals
    This is great wisdom, not to be hasty in action, or stubborn in our own opinions.|Thomas à Kempis, The Imitation of Christ
    Wisely and slow; they stumble that run fast.|Shakespeare, Romeo and Juliet
    You give but little when you give of your possessions. It is when you give of yourself that you truly give.|Kahlil Gibran, The Prophet
    No man is born wise; but wisdom and virtue require a tutor, though we can easily learn to be vicious without a master.|Seneca, Morals
    He who seeks to know what is said about him, who digs up spiteful tales even if they were told in secret, is himself the destroyer of his own peace of mind.|Seneca, On Anger
    Fire tries gold, misfortune tries brave men.|Seneca, On Providence
    """

    /// Douay-Rheims, a Catholic translation in the public domain. Its Psalms follow the older
    /// numbering, so the usual number is added where it differs.
    static let scripture = """
    In the morning sow thy seed, and in the evening let not thy hand cease.|Ecclesiastes 11:6
    Commit thy way to the Lord, and trust in him, and he will do it.|Psalm 36:5 (37)
    The tongue of the wise is health.|Proverbs 12:18
    And stretch out thy hand to the poor, that thy expiation and thy blessing may be perfected.|Sirach 7:36
    But above all these things have charity, which is the bond of perfection.|Colossians 3:14
    I have fought a good fight: I have finished my course: I have kept the faith.|2 Timothy 4:7
    For thou lovest all things that are, and hatest none of the things which thou hast made.|Wisdom 11:25
    He who hath begun a good work in you will perfect it unto the day of Christ Jesus.|Philippians 1:6
    Do ye manfully, and let your heart be strengthened, all ye that hope in the Lord.|Psalm 30:25 (31)
    He that hideth his sins, shall not prosper: but he that shall confess, and forsake them, shall obtain mercy.|Proverbs 28:13
    Behold with your eyes how I have laboured a little, and have found much rest to myself.|Sirach 51:35
    The love of our neighbour worketh no evil. Love therefore is the fulfilling of the law.|Romans 13:10
    God shall wipe away all tears from their eyes: and death shall be no more.|Revelation 21:4
    The things which are seen are temporal: but the things which are not seen, are eternal.|2 Corinthians 4:18
    To me, to live is Christ: and to die is gain.|Philippians 1:21
    And he shall be like a tree which is planted near the running waters, which shall bring forth its fruit, in due season. And his leaf shall not fall off.|Psalm 1:3
    Designs are brought to nothing where there is no counsel: but where there are many counsellors, they are established.|Proverbs 15:22
    And he that honoureth his mother is as one that layeth up a treasure.|Sirach 3:5
    Fear not, for I am with thee: turn not aside, for I am thy God: I have strengthened thee, and have helped thee.|Isaiah 41:10
    Fear God, and keep his commandments: for this is all man.|Ecclesiastes 12:13
    The light shineth in darkness: and the darkness did not comprehend it.|John 1:5
    Blessed are they that hunger and thirst after justice: for they shall have their fill.|Matthew 5:6
    Delight in the Lord, and he will give thee the requests of thy heart.|Psalm 36:4 (37)
    Well ordered words are as a honeycomb: sweet to the soul, and health to the bones.|Proverbs 16:24
    Be meek to hear the word, that thou mayst understand: and return a true answer with wisdom.|Sirach 5:13
    Fear is not in charity: but perfect charity casteth out fear.|1 John 4:18
    Rejoicing in hope. Patient in tribulation. Instant in prayer.|Romans 12:12
    But if any of you want wisdom, let him ask of God who giveth to all men abundantly and upbraideth not. And it shall be given him.|James 1:5
    In silence and in hope shall your strength be.|Isaiah 30:15
    This is the day which the Lord hath made: let us be glad and rejoice therein.|Psalm 117:24 (118)
    Pride goeth before destruction: and the spirit is lifted up before a fall.|Proverbs 16:18
    Be not hasty in thy tongue: and slack and remiss in thy works.|Sirach 4:34
    Come to me all you that labor and are burdened, and I will refresh you.|Matthew 11:28
    Now the God of hope fill you with all joy and peace in believing: that you may abound in hope and in the power of the Holy Ghost.|Romans 15:13
    But be ye doers of the word and not hearers only, deceiving your own selves.|James 1:22
    We walk by faith and not by sight.|2 Corinthians 5:7
    Thy word is a lamp to my feet, and a light to my paths.|Psalm 118:105 (119)
    A good name is better than great riches: and good favour is above silver and gold.|Proverbs 22:1
    The joyfulness of the heart, is the life of a man, and a never failing treasure of holiness: and the joy of a man is length of life.|Sirach 30:23
    You are the light of the world. A city seated on a mountain cannot be hid.|Matthew 5:14
    But the souls of the just are in the hand of God, and the torment of death shall not touch them.|Wisdom 3:1
    Greater love than this no man hath, that a man lay down his life for his friends.|John 15:13
    Rejoice in the Lord always: again, I say, rejoice.|Philippians 4:4
    The heavens shew forth the glory of God, and the firmament declareth the work of his hands.|Psalm 18:2 (19)
    Grief in the heart of a man shall bring him low, but with a good word he shall be made glad.|Proverbs 12:25
    Birds resort unto their like: so truth will return to them that practise her.|Sirach 27:10
    Faith is the substance of things to be hoped for, the evidence of things that appear not.|Hebrews 11:1
    In all things give thanks.|1 Thessalonians 5:18
    And now there remain faith, hope, and charity, these three: but the greatest of these is charity.|1 Corinthians 13:13
    He that observeth the wind, shall not sow: and he that considereth the clouds, shall never reap.|Ecclesiastes 11:4
    For though I should walk in the midst of the shadow of death, I will fear no evils, for thou art with me. Thy rod and thy staff, they have comforted me.|Psalm 22:4 (23)
    He that walketh with the wise, shall be wise: a friend of fools shall become like to them.|Proverbs 13:20
    In all thy works let the true word go before thee, and steady counsel before every action.|Sirach 37:20
    I shall arise, when I sit in darkness, the Lord is my light.|Micah 7:8
    Judge not, that you may not be judged.|Matthew 7:1
    Be angry: and sin not. Let not the sun go down upon your anger.|Ephesians 4:26
    I am come that they may have life and may have it more abundantly.|John 10:10
    They that sow in tears shall reap in joy.|Psalm 125:5 (126)
    Do not withhold him from doing good, who is able: if thou art able, do good thyself also.|Proverbs 3:27
    Before thou hear, answer not a word: and interrupt not others in the midst of their discourse.|Sirach 11:8
    See that none render evil for evil to any man: but ever follow that which is good towards each other and towards all men.|1 Thessalonians 5:15
    Mind the things that are above, not the things that are upon the earth.|Colossians 3:2
    All things have their season, and in their times all things pass under heaven.|Ecclesiastes 3:1
    This is my commandment, that you love one another, as I have loved you.|John 15:12
    The Lord is nigh unto all them that call upon him: to all that call upon him in truth.|Psalm 144:18 (145)
    Strength and beauty are her clothing, and she shall laugh in the latter day.|Proverbs 31:25
    Humble thy heart, and endure: incline thy ear, and receive the words of understanding: and make not haste in the time of clouds.|Sirach 2:2
    For the mountains shall be moved, and the hills shall tremble; but my mercy shall not depart from thee, and the covenant of my peace shall not be moved.|Isaiah 54:10
    Wherefore I wished, and understanding was given me: and I called upon God, and the spirit of wisdom came upon me.|Wisdom 7:7
    Better is the patient man than the presumptuous.|Ecclesiastes 7:9
    Blessed are they that mourn: for they shall be comforted.|Matthew 5:5
    He that dwelleth in the aid of the most High, shall abide under the protection of the God of Jacob.|Psalm 90:1 (91)
    The heart of man disposeth his way: but the Lord must direct his steps.|Proverbs 16:9
    Blessed is the man that shall continue in wisdom, and that shall meditate in his justice, and in his mind shall think of the all seeing eye of God.|Sirach 14:22
    In humility, let each esteem others better than themselves.|Philippians 2:3
    Take courage, and be strong. Fear not, and be not dismayed.|Joshua 1:9
    When thou shalt pass through the waters, I will be with thee, and the rivers shall not cover thee.|Isaiah 43:2
    With men this is impossible: but with God all things are possible.|Matthew 19:26
    The Lord is my light and my salvation, whom shall I fear.|Psalm 26:1 (27)
    The thoughts of the industrious always bring forth abundance.|Proverbs 21:5
    A faithful friend is a strong defence: and he that hath found him, hath found a treasure.|Sirach 6:14
    I am the light of the world. He that followeth me walketh not in darkness, but shall have the light of life.|John 8:12
    Blessed is the man that endureth temptation: for, when he hath been proved, he shall receive the crown of life which God hath promised to them that love him.|James 1:12
    Fear not, for I have redeemed thee, and called thee by thy name: thou art mine.|Isaiah 43:1
    Seek ye therefore first the kingdom of God, and his justice, and all these things shall be added unto you.|Matthew 6:33
    In the evening weeping shall have place, and in the morning gladness.|Psalm 29:6 (30)
    Soundness of heart is the life of the flesh: but envy is the rottenness of the bones.|Proverbs 14:30
    Health of the soul in holiness of justice, is better than all gold and silver: and a sound body, than immense revenues.|Sirach 30:15
    Be not conformed to this world: but be reformed in the newness of your mind.|Romans 12:2
    Whatsoever thy hand is able to do, do it earnestly.|Ecclesiastes 9:10
    God is faithful, who will not suffer you to be tempted above that which you are able.|1 Corinthians 10:13
    But I say to you, Love your enemies: do good to them that hate you: and pray for them that persecute and calumniate you.|Matthew 5:44
    Cause me to hear thy mercy in the morning; for in thee have I hoped. Make the way known to me, wherein I should walk: for I have lifted up my soul to thee.|Psalm 142:8 (143)
    Have confidence in the Lord with all thy heart, and lean not upon thy own prudence.|Proverbs 3:5
    Wine and music rejoice the heart, but the love of wisdom is above them both.|Sirach 40:20
    I am the vine: you the branches. He that abideth in me, and I in him, the same beareth much fruit: for without me you can do nothing.|John 15:5
    I will shew thee, O man, what is good, and what the Lord requireth of thee: Verily to do judgment, and to love mercy, and to walk solicitous with thy God.|Micah 6:8
    Be ye therefore merciful, as your Father also is merciful.|Luke 6:36
    Every one therefore that heareth these my words, and doth them, shall be likened to a wise man that built his house upon a rock.|Matthew 7:24
    Behold how good and how pleasant it is for brethren to dwell together in unity.|Psalm 132:1 (133)
    Hear counsel, and receive instruction, that thou mayst be wise in thy latter end.|Proverbs 19:20
    The mercy of God is beautiful in the time of affliction, as a cloud of rain in the time of drought.|Sirach 35:26
    Let not your heart be troubled. You believe in God: believe also in me.|John 14:1
    I have loved thee with an everlasting love.|Jeremiah 31:3
    And be ye kind one to another: merciful, forgiving one another, even as God hath forgiven you in Christ.|Ephesians 4:32
    But before all things have a constant mutual charity among yourselves: for charity covereth a multitude of sins.|1 Peter 4:8
    The Lord ruleth me: and I shall want nothing.|Psalm 22:1 (23)
    A joyful mind maketh age flourishing: a sorrowful spirit drieth up the bones.|Proverbs 17:22
    My son, from thy youth up receive instruction, and even to thy grey hairs thou shalt find wisdom.|Sirach 6:18
    Behold, I stand at the gate and knock. If any man shall hear my voice and open to me the door, I will come in to him and will sup with him: and he with me.|Revelation 3:20
    The grass is withered, and the flower is fallen: but the word of our Lord endureth for ever.|Isaiah 40:8
    Let every man be swift to hear, but slow to speak and slow to anger.|James 1:19
    For God so loved the world, as to give his only begotten Son: that whosoever believeth in him may not perish, but may have life everlasting.|John 3:16
    Praise the Lord, O my soul, in my life I will praise the Lord: I will sing to my God as long as I shall be.|Psalm 145:2 (146)
    He hath made all things good in their time.|Ecclesiastes 3:11
    God hath abolished the memory of the proud, and hath preserved the memory of them that are humble in mind.|Sirach 10:21
    Casting all your care upon him, for he hath care of you.|1 Peter 5:7
    He that is patient, is governed with much wisdom: but he that is impatient, exalteth his folly.|Proverbs 14:29
    Because no word shall be impossible with God.|Luke 1:37
    I am the good shepherd. The good shepherd giveth his life for his sheep.|John 10:11
    The Lord is my strength and my praise: and he is become my salvation.|Psalm 117:14 (118)
    Blessed are the poor in spirit: for theirs is the kingdom of heaven.|Matthew 5:3
    We shall say much, and yet shall want words: but the sum of our words is, He is all.|Sirach 43:29
    If one fall he shall be supported by the other: woe to him that is alone, for when he falleth, he hath none to lift him up.|Ecclesiastes 4:10
    Hast thou seen a man swift in his work? he shall stand before kings, and shall not be before those that are obscure.|Proverbs 22:29
    He that is faithful in that which is least is faithful also in that which is greater.|Luke 16:10
    Peace I leave with you: my peace I give unto you.|John 14:27
    Direct.|Psalm 89:17 (90)
    For she is the brightness of eternal light, and the unspotted mirror of God’s majesty, and the image of his goodness.|Wisdom 7:26
    Keep fidelity with a friend in his poverty, that in his prosperity also thou mayst rejoice.|Sirach 22:28
    Bear ye one another’s burdens: and so you shall fulfil the law of Christ.|Galatians 6:2
    You shall seek me, and shall find me: when you shall seek me with all your heart.|Jeremiah 29:13
    Boast not for to morrow, for thou knowest not what the day to come may bring forth.|Proverbs 27:1
    And you shall know the truth: and the truth shall make you free.|John 8:32
    And thy mercy will follow me all the days of my life. And that I may dwell in the house of the Lord unto length of days.|Psalm 22:6 (23)
    So faith also, if it have not works, is dead in itself.|James 2:17
    A workman that is a drunkard shall not be rich: and he that contemneth small things, shall fall by little and little.|Sirach 19:1
    Charity is patient, is kind.|1 Corinthians 13:4
    For where there are two or three gathered together in my name, there am I in the midst of them.|Matthew 18:20
    Wisdom is glorious, and never fadeth away.|Wisdom 6:13
    The hand of the industrious getteth riches.|Proverbs 10:4
    The Lord is nigh unto them that are of a contrite heart.|Psalm 33:19 (34)
    For we are his workmanship, created in Christ Jesus in good works, which God hath prepared that we should walk in them.|Ephesians 2:10
    Defraud not thyself of the good day, and let not the part of a good gift overpass thee.|Sirach 14:14
    And as you would that men should do to you, do you also to them in like manner.|Luke 6:31
    Blessed are the peacemakers: for they shall be called the children of God.|Matthew 5:9
    Every best gift and every perfect gift is from above, coming down from the Father of lights, with whom there is no change nor shadow of alteration.|James 1:17
    Let all your things be done in charity.|1 Corinthians 16:14
    And the words of my mouth shall be such as may please: and the meditation of my heart always in thy sight. O Lord, my helper and my Redeemer.|Psalm 18:15 (19)
    Finally, brethren, be strengthened in the Lord and in the might of his power.|Ephesians 6:10
    He that honoureth his father shall enjoy a long life: and he that obeyeth the father, shall be a comfort to his mother.|Sirach 3:7
    Comfort one another.|1 Thessalonians 5:11
    Ask, and it shall be given you: seek, and you shall find: knock, and it shall be opened to you.|Matthew 7:7
    Be nothing solicitous: but in every thing, by prayer and supplication, with thanksgiving, let your petitions be made known to God.|Philippians 4:6
    For God hath not given us the spirit of fear: but of power and of love and of sobriety.|2 Timothy 1:7
    Be still and see that I am God; I will be exalted among the nations, and I will be exalted in the earth.|Psalm 45:11 (46)
    The name of the Lord is a strong tower: the just runneth to it, and shall be exalted.|Proverbs 18:10
    Grace is like a paradise in blessings, and mercy remaineth for ever.|Sirach 40:17
    We know that to them that love God all things work together unto good.|Romans 8:28
    Blessed are the merciful: for they shall obtain mercy.|Matthew 5:7
    The continual prayer of a just man availeth much.|James 5:16
    Let us love one another: for charity is of God.|1 John 4:7
    I have lifted up my eyes to the mountains, from whence help shall come to me.|Psalm 120:1 (121)
    Pray without ceasing.|1 Thessalonians 5:17
    My son, do thou nothing without counsel, and thou shalt not repent when thou hast done.|Sirach 32:24
    Though our outward man is corrupted, yet the inward man is renewed day by day.|2 Corinthians 4:16
    For where thy treasure is, there is thy heart also.|Matthew 6:21
    I am the resurrection and the life: he that believeth in me, although he be dead, shall live.|John 11:25
    The patient man is better than the valiant: and he that ruleth his spirit, than he that taketh cities.|Proverbs 16:32
    Give glory to the Lord, for he is good: for his mercy endureth for ever.|Psalm 106:1 (107)
    And hospitality do not forget: for by this some, being not aware of it, have entertained angels.|Hebrews 13:2
    A wise man shall inherit honour among his people, and his name shall live for ever.|Sirach 37:29
    Be not overcome by evil: but overcome evil by good.|Romans 12:21
    Behold I am with you all days, even to the consummation of the world.|Matthew 28:20
    A new commandment I give unto you: That you love one another, as I have loved you, that you also love one another.|John 13:34
    But the fruit of the Spirit is, charity, joy, peace, patience, benignity, goodness, longanimity.|Galatians 5:22
    I will love thee, O Lord, my strength.|Psalm 17:2 (18)
    If thou canst believe, all things are possible to him that believeth.|Mark 9:22
    The fear of the Lord is honour, and glory, and gladness, and a crown of joy.|Sirach 1:11
    God is charity: and he that abideth in charity abideth in God, and God in him.|1 John 4:16
    Blessed are the clean of heart: for they shall see God.|Matthew 5:8
    The old things are passed away. Behold all things are made new.|2 Corinthians 5:17
    By the grace of God, I am what I am.|1 Corinthians 15:10
    I will give thee understanding, and I will instruct thee in this way, in which thou shalt go.|Psalm 31:8 (32)
    All whatsoever you do in word or in work, do all in the name of the Lord Jesus Christ, giving thanks to God and the Father by him.|Colossians 3:17
    In all thy works be quick, and no infirmity shall come to thee.|Sirach 31:27
    I have learned, in whatsoever state I am, to be content therewith.|Philippians 4:11
    So let your light shine before men, that they may see your good works, and glorify your Father who is in heaven.|Matthew 5:16
    Make straight the path for thy feet, and all thy ways shall be established.|Proverbs 4:26
    Beareth all things, believeth all things, hopeth all things, endureth all things.|1 Corinthians 13:7
    Know ye that the Lord he is God: he made us, and not we ourselves.|Psalm 99:3 (100)
    It is he that giveth strength to the weary, and increaseth force and might to them that are not.|Isaiah 40:29
    Gold and silver make the feet stand sure: but wise counsel is above them both.|Sirach 40:25
    Think of the Lord in goodness, and seek him in simplicity of heart.|Wisdom 1:1
    For where your treasure is, there will your heart be also.|Luke 12:34
    With all humility and mildness, with patience, supporting one another in charity.|Ephesians 4:2
    He that is a friend loveth at all times: and a brother is proved in distress.|Proverbs 17:17
    Create a clean heart in me, O God: and renew a right spirit within my bowels.|Psalm 50:12 (51)
    As every man hath received grace, ministering the same one to another: as good stewards of the manifold grace of God.|1 Peter 4:10
    The greater thou art, the more humble thyself in all things, and thou shalt find grace before God.|Sirach 3:20
    Blessed be the man that trusteth in the Lord, and the Lord shall be his confidence.|Jeremiah 17:7
    And the peace of God, which surpasseth all understanding, keep your hearts and minds in Christ Jesus.|Philippians 4:7
    I live, now not I: but Christ liveth in me.|Galatians 2:20
    To speak a word in due time, is like apples of gold on beds of silver.|Proverbs 25:11
    The Lord is compassionate and merciful: longsuffering and plenteous in mercy.|Psalm 102:8 (103)
    It is better therefore that two should be together, than one: for they have the advantage of their society.|Ecclesiastes 4:9
    I found much wisdom in myself, and profited much therein.|Sirach 51:22
    It is good to wait with silence for the salvation of God.|Lamentations 3:26
    Forgetting the things that are behind and stretching forth myself to those that are before.|Philippians 3:13
    Let us go therefore with confidence to the throne of grace: that we may obtain mercy and find grace in seasonable aid.|Hebrews 4:16
    Iron sharpeneth iron, so a man sharpeneth the countenance of his friend.|Proverbs 27:17
    As the hart panteth after the fountains of water; so my soul panteth after thee, O God.|Psalm 41:2 (42)
    Blessed are the meek: for they shall possess the land.|Matthew 5:4
    Hast thou heard a word against thy neighbour? let it die within thee, trusting that it will not burst thee.|Sirach 19:10
    Arise, be enlightened, O Jerusalem: for thy light is come, and the glory of the Lord is risen upon thee.|Isaiah 60:1
    For after this cometh night, but no evil can overcome wisdom.|Wisdom 7:30
    My soul doth magnify the Lord.|Luke 1:46
    Where there is no governor, the people shall fall: but there is safety where there is much counsel.|Proverbs 11:14
    Conduct me, O Lord, in thy way, and I will walk in thy truth: let my heart rejoice that it may fear thy name.|Psalm 85:11 (86)
    God loveth a cheerful giver.|2 Corinthians 9:7
    But above all these things pray to the most High, that he may direct thy way in truth.|Sirach 37:19
    But they that hope in the Lord shall renew their strength, they shall take wings as eagles, they shall run and not be weary, they shall walk and not faint.|Isaiah 40:31
    I know the thoughts that I think towards you, saith the Lord, thoughts of peace, and not of affliction.|Jeremiah 29:11
    My brethren, count it all joy, when you shall fall into divers temptations.|James 1:2
    A mild answer breaketh wrath: but a harsh word stirreth up fury.|Proverbs 15:1
    Cast thy care upon the Lord, and he shall sustain thee: he shall not suffer the just to waver for ever.|Psalm 54:23 (55)
    My little children, let us not love in word nor in tongue, but in deed and in truth.|1 John 3:18
    The soul of him that feareth the Lord is blessed.|Sirach 34:17
    My grace is sufficient for thee: for power is made perfect in infirmity.|2 Corinthians 12:9
    The Lord is good to them that hope in him, to the soul that seeketh him.|Lamentations 3:25
    Thou shalt love the Lord thy God with thy whole heart and with thy whole soul and with thy whole mind.|Matthew 22:37
    Lay open thy works to the Lord: and thy thoughts shall be directed.|Proverbs 16:3
    Our God is our refuge and strength: a helper in troubles, which have found us exceedingly.|Psalm 45:2 (46)
    I am the way, and the truth, and the life.|John 14:6
    When I was yet young, before I wandered about, I sought for wisdom openly in my prayer.|Sirach 51:18
    Rejoice with them that rejoice: weep with them that weep.|Romans 12:15
    For the Son of man also is not come to be ministered unto: but to minister and to give his life a redemption for many.|Mark 10:45
    Be not therefore solicitous for to morrow; for the morrow will be solicitous for itself.|Matthew 6:34
    He that hath mercy on the poor, lendeth to the Lord: and he will repay him.|Proverbs 19:17
    To the righteous a light is risen up in darkness.|Psalm 111:4 (112)
    He that loveth not knoweth not God: for God is charity.|1 John 4:8
    Work your work before the time, and he will give you your reward in his time.|Sirach 51:38
    Therefore, whether you eat or drink, or whatsoever else you do, do all to the glory of God.|1 Corinthians 10:31
    Seek ye the Lord, while he may be found: call upon him, while he is near.|Isaiah 55:6
    Whatsoever you do, do it from the heart, as to the Lord, and not to men.|Colossians 3:23
    To do mercy and judgment, pleaseth the Lord more than victims.|Proverbs 21:3
    O taste, and see that the Lord is sweet: blessed is the man that hopeth in him.|Psalm 33:9 (34)
    Let us therefore love God: because God first hath loved us.|1 John 4:19
    Ye that fear the Lord, love him, and your hearts shall be enlightened.|Sirach 2:10
    Watch ye: stand fast in the faith: do manfully and be strengthened.|1 Corinthians 16:13
    All things therefore whatsoever you would that men should do to you, do you also to them. For this is the law and the prophets.|Matthew 7:12
    Jesus Christ, yesterday, and today: and the same for ever.|Hebrews 13:8
    Hatred stirreth up strifes: and charity covereth all sins.|Proverbs 10:12
    I will praise thee, for thou art fearfully magnified: wonderful are thy works, and my soul knoweth right well.|Psalm 138:14 (139)
    Draw nigh to God: and he will draw nigh to you.|James 4:8
    The root of wisdom is to fear the Lord: and the branches thereof are long-lived.|Sirach 1:25
    Give: and it shall be given to you.|Luke 6:38
    If God be for us, who is against us?|Romans 8:31
    I can do all things in him who strengtheneth me.|Philippians 4:13
    For a just man shall fall seven times, and shall rise again: but the wicked shall fall down into evil.|Proverbs 24:16
    My help is from the Lord, who made heaven and earth.|Psalm 120:2 (121)
    In the world you shall have distress. But have confidence. I have overcome the world.|John 16:33
    My son, in thy good deeds, make no complaint, and when thou givest any thing, add not grief by an evil word.|Sirach 18:15
    Behold, I make all things new.|Revelation 21:5
    Therefore I say unto you, all things, whatsoever you ask when ye pray, believe that you shall receive: and they shall come unto you.|Mark 11:24
    And in doing good, let us not fail. For in due time we shall reap, not failing.|Galatians 6:9
    Blessed is the man that findeth wisdom, and is rich in prudence.|Proverbs 3:13
    For he hath given his angels charge over thee; to keep thee in all thy ways.|Psalm 90:11 (91)
    Take up my yoke upon you, and learn of me, because I am meek, and humble of heart: And you shall find rest to your souls.|Matthew 11:29
    Have pity on thy own soul, pleasing God, and contain thyself: gather up thy heart in his holiness: and drive away sadness far from thee.|Sirach 30:24
    The heart of the wise is understood in wisdom, and a good ear will hear wisdom with all desire.|Sirach 3:31
    Much experience is the crown of old men, and the fear of God is their glory.|Sirach 25:8
    A holy man continueth in wisdom as the sun: but a fool is changed as the moon.|Sirach 27:12
    In all thy ways think on him, and he will direct thy steps.|Proverbs 3:6
    Unless the Lord build the house, they labour in vain that build it.|Psalm 126:1 (127)
    For gold and silver are tried in the fire, but acceptable men in the furnace of humiliation.|Sirach 2:5
    If thou wouldst get a friend, try him before thou takest him, and do not credit him easily.|Sirach 6:7
    For according to his greatness, so also is his mercy with him.|Sirach 2:23
    For thy soul be not ashamed to say the truth.|Sirach 4:24
    And every excellent work shall be justified: and the worker thereof shall be honoured therein.|Sirach 14:21
    With all watchfulness keep thy heart, because life issueth out from it.|Proverbs 4:23
    Expect the Lord, do manfully, and let thy heart take courage, and wait thou for the Lord.|Psalm 26:14 (27)
    The wisdom of the humble shall exalt his head, and shall make him sit in the midst of great men.|Sirach 11:1
    How great is he that findeth wisdom and knowledge! but there is none above him that feareth the Lord.|Sirach 25:13
    Although thou hast drawn a sword at a friend, despair not: for there may be a returning. To a friend.|Sirach 22:26
    Forget not thy friend in thy mind, and be not unmindful of him in thy riches.|Sirach 37:6
    Better is he that laboureth, and aboundeth in all things, than he that boasteth himself and wanteth bread.|Sirach 10:30
    To fear God is the fulness of wisdom, and fulness is from the fruits thereof.|Sirach 1:20
    With expectation I have waited for the Lord, and he was attentive to me.|Psalm 39:2 (40)
    Blessed is he that findeth a true friend, and that declareth justice to an ear that heareth.|Sirach 25:12
    Be steadfast in the way of the Lord, and in the truth of thy judgment, and in knowledge, and let the word of peace and justice keep with thee.|Sirach 5:12
    Wisdom inspireth life into her children, and protecteth them that seek after her, and will go before them in the way of justice.|Sirach 4:12
    He that feareth the Lord shall tremble at nothing, and shall not be afraid: for he is his hope.|Sirach 34:16
    All the works of the Lord are good, and he will furnish every work in due time.|Sirach 39:39
    Forgive thy neighbour if he hath hurt thee: and then shall thy sins be forgiven to thee when thou prayest.|Sirach 28:2
    Be subject to the Lord and pray to him.|Psalm 36:7 (37)
    Believe God, and he will recover thee: and direct thy way, and trust in him. Keep his fear, and grow old therein.|Sirach 2:6
    Happy is he that hath had no sadness of his mind, and who is not fallen from his hope.|Sirach 14:2
    Shall not the dew assuage the heat? so also the good word is better than the gift.|Sirach 18:16
    A patient man shall bear for a time, and afterwards joy shall be restored to him.|Sirach 1:29
    In every gift shew a cheerful countenance, and sanctify thy tithes with joy.|Sirach 35:11
    Give not up thy soul to sadness, and afflict not thyself in thy own counsel.|Sirach 30:22
    Bless the Lord, O my soul, and never forget all he hath done for thee.|Psalm 102:2 (103)
    Before judgment prepare thee justice, and learn before thou speak.|Sirach 18:19
    Nothing can be compared to a faithful friend, and no weight of gold and silver is able to countervail the goodness of his fidelity.|Sirach 6:15
    My son, if thou wilt attend to me, thou shalt learn: and if thou wilt apply thy mind, thou shalt be wise.|Sirach 6:33
    For it is easy in the eyes of God on a sudden to make the poor man rich.|Sirach 11:23
    A sweet word multiplieth friends, and appeaseth enemies, and a gracious tongue in a good man aboundeth.|Sirach 6:5
    There is no riches above the riches of the health of the body: and there is no pleasure above the joy of the heart.|Sirach 30:16
    I set the Lord always in my sight: for he is at my right hand, that I be not moved.|Psalm 15:8 (16)
    The things that thou hast not gathered in thy youth, how shalt thou find them in thy old age?|Sirach 25:5
    Be steadfast in thy covenant, and be conversant therein, and grow old in the work of thy commandments.|Sirach 11:21
    In all thy works remember thy last end, and thou shalt never sin.|Sirach 7:40
    Be in peace with many, but let one of a thousand be thy counsellor.|Sirach 6:6
    All wisdom is from the Lord God, and hath been always with him, and is before all time.|Sirach 1:1
    Take all that shall be brought upon thee: and in thy sorrow endure, and in thy humiliation keep patience.|Sirach 2:4
    I sought the Lord, and he heard me; and he delivered me from all my troubles.|Psalm 33:5 (34)
    Do no evils, and no evils shall lay hold of thee.|Sirach 7:1
    Before prayer prepare thy soul: and be not as a man that tempteth God.|Sirach 18:23
    Hate not laborious works, nor husbandry ordained by the most High.|Sirach 7:16
    Good things and evil, life and death, poverty and riches, are from God.|Sirach 11:14
    The gift of God abideth with the just, and his advancement shall have success for ever.|Sirach 11:17
    The fear of the Lord shall delight the heart, and shall give joy, and gladness, and length of days.|Sirach 1:12
    Why art thou cast down, O my soul? and why dost thou disquiet me? Hope thou in God, for I will still give praise to him: the salvation of my countenance, and my God.|Psalm 41:12 (42)
    Thy words have I hidden in my heart, that I may not sin against thee.|Psalm 118:11 (119)
    My son, do thy works in meekness, and thou shalt be beloved above the glory of men.|Sirach 3:19
    Son, defraud not the poor of alms, and turn not away thy eyes from the poor.|Sirach 4:1
    A faithful friend is the medicine of life and immortality: and they that fear the Lord, shall find him.|Sirach 6:16
    Come to her as one that plougheth, and soweth, and wait for her good fruits.|Sirach 6:19
    Wait on God with patience: join thyself to God, and endure, that thy life may be increased in the latter end.|Sirach 2:3
    And establish within thyself a heart of good counsel: for there is no other thing of more worth to thee than it.|Sirach 37:17
    For better is one day in thy courts above thousands.|Psalm 83:11 (84)
    Strive for justice for thy soul, and even unto death fight for justice, and God will overthrow thy enemies for thee.|Sirach 4:33
    In the day of good things be not unmindful of evils: and in the day of evils be not unmindful of good things.|Sirach 11:27
    A cheerful and good heart is always feasting: for his banquets are prepared with diligence.|Sirach 30:27
    Do good to thy friend before thou die, and according to thy ability, stretching out thy hand give to the poor.|Sirach 14:13
    """
}
