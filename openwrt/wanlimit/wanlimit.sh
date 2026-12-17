set -o pipefail
/usr/libexec/firewall/wanlimit.uc | nft -f -
