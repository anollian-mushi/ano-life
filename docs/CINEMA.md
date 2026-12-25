# AnoCinema

Movie information and pictures come from The Movie Database (TMDB). Watchlist, stars, reviews,
viewing dates, collections and movie nights belong to the user and stay on the iPhone.

## TMDB's terms (version of 20 October 2023)

| Rule | How AnoLife follows it |
|---|---|
| Notice and logo, less prominent than the app's own | Below the AnoCinema page and in its settings |
| Nothing cached longer than six months | Lists, details and pictures are deleted after 170 days (when AnoCinema opens) |
| Non-commercial use only without an agreement | AnoLife is personal and free |
| No use "in connection with" machine learning or AI applications | No TMDB data may reach AnoAI. Ask TMDB in writing before the two are connected in any way |

The user's records keep only the TMDB number, title and year. Details are fetched again after a
restore, so backups contain none of TMDB's descriptions, credits or pictures.

## Suggestions

`MovieTaste` in AnoCore, plain arithmetic, no AI. Each watched, rated or favourite movie counts for or
against its genres, directors, first five actors and decade: one star is -1, three stars 0, five
stars +1; a favourite adds to that; watching without rating counts a little. Averages are pulled towards
zero while there are few movies. At least three movies are needed. TMDB's score only settles near ties.

AnoLife asks TMDB for movies of the best two genres, directors and actors, then ranks them
together with the watchlist on the phone. A reason that repeats weighs less each time, so one
director cannot fill the list. TMDB sees those searches, never the ratings. Every
suggestion says why it was chosen. Without internet the last results are ranked again.

## Roulette and movie nights

The roulette draws from all TMDB pages that fit the filters (at least 100 votes), or from the
watchlist without internet. Movie nights are for people in the same room: votes are counts made on one iPhone,
a tie is drawn at random and the app says so. Sharing sends plain text.

## Tests

Tests use invented movies. `MovieTests.testRealAnswers` reads real answers when `TMDB_ANSWERS`
names a folder with them; they are not in the repository.

## Planned: TV series (after 0.9.1)

Agreed with the owner on 2026-12-25: search finds everything TMDB has (movies, series of every kind, people), with a label
for movie or series. Series get the same watchlist, rating, review, favourites, collections and movie nights. They are followed
by season and episode, and the app remembers where the owner stopped; a season or the whole series can be ticked at once.
Movies and series have separate numbers on TMDB, so the same number can mean one of each: records need the kind as well.
