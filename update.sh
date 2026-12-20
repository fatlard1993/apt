#!/usr/bin/env bash
# Brings the apt repository on this repository's packages release in line with the .deb files the newest releases of
# each repository in sources carry: new ones are added, the index is rebuilt and signed, and old ones are removed.
set -euo pipefail

repo="${GITHUB_REPOSITORY:?}"
tag=packages
base="https://github.com/$repo/releases/download/$tag/"
work="$(mktemp -d)"
mkdir "$work/pool"

if ! gh release view "$tag" -R "$repo" >/dev/null 2>&1; then
	gh release create "$tag" -R "$repo" --title 'apt repository' --notes 'The .deb files and signed index of the apt repository this repository README sets up.'
fi

# Every .deb wanted, as "<source> <release tag> <file>"
while read -r source keep; do
	case "$source" in '' | '#'*) continue ;; esac
	for release in $(gh release list -R "$source" --exclude-drafts --exclude-pre-releases -L "$keep" --json tagName -q '.[].tagName'); do
		gh release view "$release" -R "$source" --json assets -q '.assets[].name | select(endswith(".deb"))' |
			while read -r file; do echo "$source $release $file"; done
	done
done < sources | sort -k3 > "$work/wanted"

cut -d' ' -f3 "$work/wanted" > "$work/wanted-files"
gh release view "$tag" -R "$repo" --json assets -q '.assets[].name | select(endswith(".deb"))' | sort > "$work/have"
indexed="$(gh release view "$tag" -R "$repo" --json assets -q '[.assets[].name | select(. == "InRelease")] | length')"

if cmp -s "$work/wanted-files" "$work/have" && [ "$indexed" = 1 ] && [ "${FORCE:-false}" != true ]; then
	echo "The repository already serves the $(wc -l < "$work/have") .deb files wanted"
	exit 0
fi
if [ ! -s "$work/wanted-files" ]; then
	echo '::notice::No repository in sources has a .deb in its newest releases yet, so there is nothing to serve'
	exit 0
fi

echo "Fetching $(wc -l < "$work/wanted") .deb files"
while read -r source release file; do
	gh release download "$release" -R "$source" -p "$file" -D "$work/pool"
done < "$work/wanted"

for file in $(comm -23 "$work/wanted-files" "$work/have"); do
	echo "Adding $file"
	gh release upload "$tag" -R "$repo" "$work/pool/$file"
done

export GNUPGHOME="$work/gnupg"
mkdir -m 700 "$GNUPGHOME"
printf '%s\n' "${APT_SIGNING_KEY:?No APT_SIGNING_KEY secret, so the index cannot be signed}" | gpg --batch --quiet --import
(
	cd "$work/pool"
	apt-ftparchive packages . > Packages
	gzip -9kn Packages
	apt-ftparchive \
		-o APT::FTPArchive::Release::Origin=fatlard1993 \
		-o APT::FTPArchive::Release::Label=fatlard1993 \
		-o "APT::FTPArchive::Release::Description=Packages from fatlard1993's projects" \
		release . > "$work/Release"
	mv "$work/Release" Release
	gpg --batch --yes --clearsign -o InRelease Release
	gpg --batch --yes --armor --detach-sign -o Release.gpg Release
	gpg --batch --export > fatlard1993.gpg
)
gh release upload "$tag" -R "$repo" --clobber \
	"$work/pool/Packages" "$work/pool/Packages.gz" "$work/pool/Release" "$work/pool/InRelease" "$work/pool/Release.gpg" \
	"$work/pool/fatlard1993.gpg"

for file in $(comm -13 "$work/wanted-files" "$work/have"); do
	echo "Removing $file"
	gh release delete-asset "$tag" "$file" -R "$repo" -y
done

cp "$work/wanted-files" packages.txt
echo changed=true >> "${GITHUB_OUTPUT:-/dev/null}"
echo "The repository at $base serves:"
cat packages.txt
