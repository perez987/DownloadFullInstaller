# Release notes

## 6.2.5 (0625)

The first time the app runs, it now recognises system languages with a regional code, such as Brazilian Portuguese, Simplified Chinese and Canadian French, instead of defaulting to English or French.

When Apple's server returns an error, the message now shows its HTTP status instead of saying that the file could not be saved.

Downloads now release their memory when they finish, fail or are cancelled. The app code has also been simplified, with no other changes in how it works.

## 6.2.4 (0624)

Creating the installer app no longer fails when the Apple installer inside `BaseSystem.dmg` has its `SharedSupport` folder as a symbolic link.

The warning shown when you try to quit while an installer app is being created is now translated into all supported languages.

## 6.2.3 (0623)

The green checkmark on downloaded installers is now refreshed each time the app comes to the foreground, so it disappears if you delete the file in Finder, without having to change the catalog or macOS version.

## 6.2.2 (0622)

Changing the language now quits and reopens the app automatically, so the new language takes effect at once instead of asking you to restart the app yourself. If downloads are in progress, the app warns first that restarting will cancel them.

## 6.2.0 (0620)

Scripts were added to automate the creation of the signed release and the DMG file, as well as the uploading of the latter to the GitHub repository, with a corresponding update to the `appcast.xml` file. There are no changes to the app's code, other than an update to the version and build number; this addition is solely intended to streamline the maintainer's workflow.
