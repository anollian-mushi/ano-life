# 0007: The owner's TMDB key is typed into the app

The first plan was a backend that holds the TMDB key. AnoLife has one user, who has their own free
key, and a server would cost money and see every search. So the key is entered in AnoCinema's
settings and kept in the iPhone's keychain. It is not in the source, the IPA, backups or logs, and
it goes only to `api.themoviedb.org`.

If AnoLife is ever given to other people, each needs their own key, or the backend plan returns.
