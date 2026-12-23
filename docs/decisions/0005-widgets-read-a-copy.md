# 0005: Widgets read a copy; the database stays in the app

The first plan was to move the database into the App Group. AnoLife is installed with a free
Apple ID through Sideloadly, which signs it again every week and may rename or omit the App
Group. A database stored there could seem to vanish after a routine reinstall.

So the database stays in the app's own folder and widgets get a small copy. If the App Group
is missing, widgets show a setup message and nothing else changes. The cost is that a task
ticked off in a widget reaches the database only when the app next opens.
