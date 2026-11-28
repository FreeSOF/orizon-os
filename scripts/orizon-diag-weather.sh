#!/bin/bash
# orizon-diag-weather — why does the ORIZON weather widget show no weather?
# The widget asks three internet services (a place by IP, the geocoder and the forecast of Open-Meteo). This checks the
# usual reasons one by one and says what is wrong:      orizon-diag-weather
G='\033[0;32m'; R='\033[0;31m'; Y='\033[1;33m'; N='\033[0m'

echo "== clock (a wrong date makes every https certificate 'expired')"
date
if command -v timedatectl >/dev/null 2>&1; then
    timedatectl 2>/dev/null | grep -E 'Time zone|System clock synchronized|NTP service'
fi

echo; echo "== curl"
if ! command -v curl >/dev/null 2>&1; then echo -e "${R}curl is not installed${N}  ->  sudo apt install curl"; exit 1; fi

check() {
    local name="$1" url="$2" code msg errf
    errf=$(mktemp)
    code=$(curl -sS -L --max-time 15 -o /dev/null -w '%{http_code}' "$url" 2>"$errf"); msg=$(cat "$errf"); rm -f "$errf"
    if [ "$code" = "200" ]; then echo -e "  ${G}ok${N}    $name"
    else echo -e "  ${R}FAIL${N}  $name  ->  ${msg:-HTTP $code}"; fi
}
check "place by IP        (ipwho.is)"                      "https://ipwho.is/"
check "place by IP, spare (get.geojs.io)"                  "https://get.geojs.io/v1/ip/geo.json"
check "city search        (geocoding-api.open-meteo.com)"  "https://geocoding-api.open-meteo.com/v1/search?count=1&name=Moscow"
check "forecast           (api.open-meteo.com)"            "https://api.open-meteo.com/v1/forecast?latitude=55.75&longitude=37.62&current=temperature_2m"

echo; echo "== certificates"
if [ -s /etc/ssl/certs/ca-certificates.crt ]; then echo -e "  ${G}ok${N}    /etc/ssl/certs/ca-certificates.crt"
else echo -e "  ${R}missing${N}  ->  sudo apt install ca-certificates && sudo update-ca-certificates"; fi

echo; echo "== the widget itself"
echo "The widget first uses Qt's own request and, if that fails, the same request with curl. When something fails,"
echo "the reason is shown in the flyout of the widget (click it) and in its tooltip."
echo "If the lines above are all 'ok' but the widget still shows nothing: restart Plasma:  kquitapp5 plasmashell; kstart5 plasmashell"
echo "If a city is set in the widget settings and it is not found, clear it (empty = by IP)."
