"""Set up APK/AAB signing in the generated Android project.

Default (development): sign with ci/debug.keystore. That key is public, so it
must never be used for a build given to customers.

With --release: sign with the private upload key described by these
environment variables, and fail if any is missing:
    ANDROID_KEYSTORE_PATH      path of the .jks file (outside the repository)
    ANDROID_KEYSTORE_PASSWORD
    ANDROID_KEY_ALIAS
    ANDROID_KEY_PASSWORD
Gradle reads the values from the environment; they are never written to disk.

The settings are appended as a separate `android { }` block, so the generated
file is otherwise untouched."""
import os
import pathlib
import sys

MARKER = "// Added by ci/apply_signing.py"
RELEASE_VARS = (
    "ANDROID_KEYSTORE_PATH",
    "ANDROID_KEYSTORE_PASSWORD",
    "ANDROID_KEY_ALIAS",
    "ANDROID_KEY_PASSWORD",
)

DEV_BLOCK = '''

// Added by ci/apply_signing.py: stable development key for every build.
android {
    signingConfigs {
        getByName("debug") {
            storeFile = rootProject.file("../ci/debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }
}
'''

RELEASE_BLOCK = '''

// Added by ci/apply_signing.py: private upload key, read from the environment.
android {
    signingConfigs {
        create("release") {
            storeFile = file(System.getenv("ANDROID_KEYSTORE_PATH"))
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
'''


def main() -> None:
    release = "--release" in sys.argv[1:]
    if release:
        missing = [v for v in RELEASE_VARS if not os.environ.get(v)]
        if missing:
            sys.exit("Release signing is not configured. Missing: " + ", ".join(missing))
        if not pathlib.Path(os.environ["ANDROID_KEYSTORE_PATH"]).is_file():
            sys.exit("ANDROID_KEYSTORE_PATH does not point to a file")

    gradle = pathlib.Path("android/app/build.gradle.kts")
    src = gradle.read_text()
    if MARKER in src:
        sys.exit("Signing is already set. Regenerate the android/ folder first.")
    gradle.write_text(src.rstrip() + (RELEASE_BLOCK if release else DEV_BLOCK))
    print("signing config set:", "release" if release else "development")


if __name__ == "__main__":
    main()
