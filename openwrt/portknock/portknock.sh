set -o pipefail
/usr/libexec/firewall/portknock.uc | nft -f -
