export ANDROID_HOME="$HOME/Library/Android/sdk"
if [ -d "$ANDROID_HOME" ]; then
    path=(
        "$ANDROID_HOME/emulator"
        "$ANDROID_HOME/platform-tools"
        "$ANDROID_HOME/cmdline-tools/latest/bin"
        $path
    )
fi
