#!/bin/bash

set -e

if ! git diff --quiet HEAD; then
    echo "Release aborted because there are uncommitted files\n" 1>&2
    exit 1
fi

VERSION=($(sed -n 's|.*spec.version.*"\([^"]*\)".*|\1|p' MindSDK.podspec | tr . ' '))

VERSION[2]="$(sed 's|-SNAPSHOT||' <<< ${VERSION[2]})"
sed -i '' "s|\(.*spec.version.*\"\)[^\"]*\(\".*\)|\1${VERSION[0]}.${VERSION[1]}.${VERSION[2]}\2|" MindSDK.podspec
git commit -a -m "Prepare release ${VERSION[0]}.${VERSION[1]}.${VERSION[2]}"
git tag "${VERSION[0]}.${VERSION[1]}.${VERSION[2]}"
git tag -f latest
git push
git push -f --tags

VERSION[1]="$((${VERSION[1]} + 1))"
VERSION[2]="${VERSION[2]}-SNAPSHOT"
sed -i '' "s|\(.*spec.version.*\"\)[^\"]*\(\".*\)|\1${VERSION[0]}.${VERSION[1]}.${VERSION[2]}\2|" MindSDK.podspec
git commit -a -m "Prepare for next development iteration"
git push
