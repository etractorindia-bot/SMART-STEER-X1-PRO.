"""Point the Android debug signing config (also used by Flutter's release
build) at ci/debug.keystore so every APK has the same signature.
Appended as a separate `android { }` block so the generated file is untouched."""
import pathlib

gradle = pathlib.Path("android/app/build.gradle.kts")
src = gradle.read_text()
block = '''

// Added by ci/apply_signing.py: stable signing key for every build.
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
if "ci/debug.keystore" not in src:
    gradle.write_text(src.rstrip() + block)
print("signing config set")
