# 0002: Foundation-only package and a minimal Xcode project

Domain logic lives in a local Swift package so it can be tested without a simulator.
The project uses Xcode 16's file-system-synchronized folders: files added to a folder
join the target automatically, so the project file stays small without a generator tool.
This raises the minimum Xcode to 16.
