"""Point the Android debug signing config (also used by Flutter's release
build) at ci/debug.keystore so every APK has the same signature."""
import pathlib, re, sys

gradle = pathlib.Path("android/app/build.gradle.kts")
src = gradle.read_text()
block = '''android {
    signingConfigs {
        getByName("debug") {
            storeFile = rootProject.file("../ci/debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }
'''
if "ci/debug.keystore" not in src:
    new, n = re.subn(r"^android \{\n", block, src, count=1, flags=re.M)
    if n != 1:
        sys.exit("could not find 'android {' in build.gradle.kts")
    gradle.write_text(new)
print("signing config set")
