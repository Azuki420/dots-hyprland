pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtPositioning

import qs.modules.common

Singleton {
    id: root
    // 10 minute
    readonly property int fetchInterval: Config.options.bar.weather.fetchInterval * 60 * 1000
    readonly property string locationMode: Config.options.bar.weather.locationMode ?? "auto"
    readonly property string city: Config.options.bar.weather.city
    readonly property bool useUSCS: Config.options.bar.weather.useUSCS
    property bool gpsActive: root.locationMode === "auto" && Config.options.bar.weather.enableGPS

    onUseUSCSChanged: {
        root.getData();
    }
    onLocationModeChanged: {
        if (root.gpsActive) {
            positionSource.start();
        } else {
            positionSource.stop();
        }
        root.getData();
    }
    onCityChanged: {
        if (root.locationMode === "custom") {
            cityDebounceTimer.restart();
        }
    }

    Timer {
        id: cityDebounceTimer
        interval: 500
        repeat: false
        onTriggered: root.getData()
    }

    property var location: ({
        valid: false,
        lat: 0,
        lon: 0
    })

    readonly property string timeFormat: Config.options?.time.format ?? "hh:mm"
    onTimeFormatChanged: {
        if (root.data?.sunriseRaw !== undefined) {
            const updated = Object.assign({}, root.data);
            updated.sunrise = root.formatTime(updated.sunriseRaw);
            updated.sunset = root.formatTime(updated.sunsetRaw);
            root.data = updated;
        }
    }

    readonly property bool isNight: {
        const parseTimeMinutes = (str) => {
            if (!str || typeof str !== "string") return -1;
            const m = str.trim().match(/^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?$/i);
            if (!m) return -1;
            let h = parseInt(m[1], 10);
            if (m[3]) {
                h = h % 12;
                if (m[3].toUpperCase() === "PM") h += 12;
            }
            return h * 60 + parseInt(m[2], 10);
        };
        const sunriseMin = parseTimeMinutes(root.data?.sunrise);
        const sunsetMin = parseTimeMinutes(root.data?.sunset);
        const timeStr = String(DateTime.time ?? "");
        const nowMatch = timeStr.match(/(\d{1,2}):(\d{2})/);
        let nowMin = -1;
        if (nowMatch) {
            let h = parseInt(nowMatch[1], 10);
            const isPm = /pm/i.test(timeStr);
            const isAm = /am/i.test(timeStr);
            if (isPm && h < 12) h += 12;
            if (isAm && h === 12) h = 0;
            nowMin = h * 60 + parseInt(nowMatch[2], 10);
        } else {
            const d = new Date();
            nowMin = d.getHours() * 60 + d.getMinutes();
        }
        if (sunriseMin >= 0 && sunsetMin >= 0) {
            return nowMin < sunriseMin || nowMin >= sunsetMin;
        }
        return nowMin < 360 || nowMin >= 1200;
    }

    property var data: ({
        uv: "--",
        humidity: "--",
        sunrise: "--",
        sunset: "--",
        windDir: "--",
        wCode: "113",
        city: "--",
        wind: "--",
        precip: "--",
        visib: "--",
        press: "--",
        temp: "--°",
        tempFeelsLike: "--°",
        lastRefresh: "--",
    })

    function wmoToWwoCode(wmo) {
        const map = {
            0: "113",
            1: "113",
            2: "116",
            3: "119",
            45: "143",
            48: "248",
            51: "263",
            53: "266",
            55: "266",
            56: "281",
            57: "284",
            61: "293",
            63: "299",
            65: "308",
            66: "311",
            67: "314",
            71: "326",
            73: "332",
            75: "338",
            77: "350",
            80: "353",
            81: "356",
            82: "359",
            85: "368",
            86: "371",
            95: "200",
            96: "386",
            99: "389"
        };
        return map[wmo] ?? "119";
    }

    function degToCompass(deg) {
        const dirs = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"];
        return dirs[Math.round(((deg ?? 0) % 360) / 22.5) % 16];
    }

    function formatTime(str) {
        if (!str || typeof str !== "string") return "--";
        const timePart = str.includes("T") ? str.split("T")[1] : str;
        const m = timePart.trim().match(/^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?/i);
        if (!m) return "--";
        let h = parseInt(m[1], 10);
        const min = parseInt(m[2], 10);
        if (m[3]) {
            h = h % 12;
            if (m[3].toUpperCase() === "PM") h += 12;
        }
        return Qt.locale().toString(new Date(2000, 0, 1, h, min), root.timeFormat);
    }

    function refineOpenMeteoData(d, cityName) {
        const cur = d?.current ?? {};
        const daily = d?.daily ?? {};
        const hourly = d?.hourly ?? {};
        const curTime = cur.time ?? "";
        let hourIdx = hourly.time ? hourly.time.indexOf(curTime.slice(0, 13) + ":00") : 0;
        if (hourIdx < 0) hourIdx = 0;

        const tempC = Math.round(cur.temperature_2m ?? 0);
        const feelsC = Math.round(cur.apparent_temperature ?? tempC);
        const windKmh = Math.round(cur.wind_speed_10m ?? 0);
        const precipMm = Number(cur.precipitation ?? 0).toFixed(1);
        const visibKm = Math.round((hourly.visibility?.[hourIdx] ?? 10000) / 1000);
        const pressHpa = Math.round(cur.surface_pressure ?? 1013);
        const uvVal = Math.round(hourly.uv_index?.[hourIdx] ?? 0);

        let result = {};
        result.uv = uvVal;
        result.humidity = Math.round(cur.relative_humidity_2m ?? 0) + "%";
        result.sunriseRaw = daily.sunrise?.[0] ?? "";
        result.sunsetRaw = daily.sunset?.[0] ?? "";
        result.sunrise = formatTime(result.sunriseRaw);
        result.sunset = formatTime(result.sunsetRaw);
        result.windDir = degToCompass(cur.wind_direction_10m);
        result.wCode = wmoToWwoCode(cur.weather_code);
        result.city = cityName || "City";

        if (root.useUSCS) {
            result.wind = Math.round(windKmh * 0.621371) + " mph";
            result.precip = (Number(precipMm) * 0.0393701).toFixed(1) + " in";
            result.visib = Math.round(visibKm * 0.621371) + " m";
            result.press = (pressHpa * 0.0145038).toFixed(1) + " psi";
            result.temp = Math.round(tempC * 9 / 5 + 32) + "°F";
            result.tempFeelsLike = Math.round(feelsC * 9 / 5 + 32) + "°F";
        } else {
            result.wind = windKmh + " km/h";
            result.precip = precipMm + " mm";
            result.visib = visibKm + " km";
            result.press = pressHpa + " hPa";
            result.temp = tempC + "°C";
            result.tempFeelsLike = feelsC + "°C";
        }
        result.lastRefresh = DateTime.time + " • " + DateTime.date;
        root.data = result;
    }

    function refineData(data) {
        let temp = {};
        temp.uv = data?.current?.uvIndex || 0;
        temp.humidity = (data?.current?.humidity || 0) + "%";
        temp.sunriseRaw = data?.astronomy?.sunrise || "";
        temp.sunsetRaw = data?.astronomy?.sunset || "";
        temp.sunrise = formatTime(temp.sunriseRaw);
        temp.sunset = formatTime(temp.sunsetRaw);
        temp.windDir = data?.current?.winddir16Point || "N";
        temp.wCode = data?.current?.weatherCode || "113";
        temp.city = data?.location?.areaName[0]?.value || "City";
        temp.temp = "";
        temp.tempFeelsLike = "";
        if (root.useUSCS) {
            temp.wind = (data?.current?.windspeedMiles || 0) + " mph";
            temp.precip = (data?.current?.precipInches || 0) + " in";
            temp.visib = (data?.current?.visibilityMiles || 0) + " m";
            temp.press = (data?.current?.pressureInches || 0) + " psi";
            temp.temp += (data?.current?.temp_F || 0);
            temp.tempFeelsLike += (data?.current?.FeelsLikeF || 0);
            temp.temp += "°F";
            temp.tempFeelsLike += "°F";
        } else {
            temp.wind = (data?.current?.windspeedKmph || 0) + " km/h";
            temp.precip = (data?.current?.precipMM || 0) + " mm";
            temp.visib = (data?.current?.visibility || 0) + " km";
            temp.press = (data?.current?.pressure || 0) + " hPa";
            temp.temp += (data?.current?.temp_C || 0);
            temp.tempFeelsLike += (data?.current?.FeelsLikeC || 0);
            temp.temp += "°C";
            temp.tempFeelsLike += "°C";
        }
        temp.lastRefresh = DateTime.time + " • " + DateTime.date;
        root.data = temp;
    }

    function getData() {
        let command = "curl -s wttr.in";

        if (root.locationMode === "custom") {
            command += `/${encodeURIComponent(root.city.trim())}`;
        } else if (root.gpsActive && root.location.valid) {
            command += `/${root.location.lat},${root.location.long}`;
        }

        // format as json
        command += "?format=j1";
        command += " | ";
        // only take the current weather, location, asytronmy data
        command += "jq -e '{current: .current_condition[0], location: .nearest_area[0], astronomy: .weather[0].astronomy[0]}'";
        fetcher.command[2] = command;
        fetcher.running = true;
    }

    function getOpenMeteoData() {
        const forecastParams = "current=temperature_2m,apparent_temperature,relative_humidity_2m,precipitation,weather_code,surface_pressure,wind_speed_10m,wind_direction_10m&hourly=visibility,uv_index&daily=sunrise,sunset&timezone=auto&forecast_days=1";
        let cmd = "";
        if (root.locationMode === "custom" && root.city.trim().length > 0) {
            const q = encodeURIComponent(root.city.trim());
            cmd = `geo=$(curl -sS "https://geocoding-api.open-meteo.com/v1/search?name=${q}&count=1") && ` +
                  `lat=$(echo "$geo" | jq -r '.results[0].latitude // empty') && ` +
                  `lon=$(echo "$geo" | jq -r '.results[0].longitude // empty') && ` +
                  `name=$(echo "$geo" | jq -r '.results[0].name // empty') && ` +
                  `[ -n "$lat" ] && curl -sS "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&${forecastParams}" | jq --arg city "$name" '{city: $city, weather: .}'`;
        } else if (root.gpsActive && root.location.valid) {
            cmd = `curl -sS "https://api.open-meteo.com/v1/forecast?latitude=${root.location.lat}&longitude=${root.location.long}&${forecastParams}" | jq '{city: "GPS", weather: .}'`;
        } else {
            cmd = `geo=$(curl -sS "https://ipapi.co/json/") && ` +
                  `lat=$(echo "$geo" | jq -r '.latitude // empty') && ` +
                  `lon=$(echo "$geo" | jq -r '.longitude // empty') && ` +
                  `name=$(echo "$geo" | jq -r '.city // empty') && ` +
                  `[ -n "$lat" ] && curl -sS "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&${forecastParams}" | jq --arg city "$name" '{city: $city, weather: .}'`;
        }
        openMeteoFetcher.command[2] = cmd;
        openMeteoFetcher.running = true;
    }

    function openForecastInBrowser() {
        const provider = Config.options.bar.weather.forecastProvider ?? "google";
        const cityName = (root.locationMode === "custom" && root.city.trim().length > 0)
            ? root.city.trim()
            : ((root.data.city && root.data.city !== "--" && root.data.city !== "City" && root.data.city !== "GPS") ? String(root.data.city) : "");
        const encodedCity = encodeURIComponent(cityName);

        const templates = {
            "google": encodedCity ? `https://www.google.com/search?q=weather+${encodedCity}` : "https://www.google.com/search?q=weather",
            "wttr": `https://wttr.in/${encodedCity}`,
            "accuweather": encodedCity ? `https://www.accuweather.com/en/search-locations?query=${encodedCity}` : "https://www.accuweather.com/",
            "windy": (root.gpsActive && root.location.valid)
                ? `https://www.windy.com/${root.location.lat}/${root.location.long}`
                : (encodedCity ? `https://www.windy.com/?q=${encodedCity}` : "https://www.windy.com/")
        };

        let url = templates[provider];
        if (provider === "custom" || !url) {
            const custom = (Config.options.bar.weather.forecastUrl ?? "").trim();
            if (custom.length === 0) {
                url = templates["google"];
            } else {
                url = custom.replace(/\{city\}/g, encodedCity);
            }
        }
        Qt.openUrlExternally(url);
        const browsers = ["firefox", "zen", "librewolf", "floorp", "chromium", "google-chrome", "brave", "vivaldi", "opera", "microsoft-edge", "qutebrowser"];
        const browserToplevel = ToplevelManager.toplevels.values.find(t => {
            const appId = (t.appId ?? "").toLowerCase();
            return browsers.some(b => appId.includes(b));
        });
        if (browserToplevel) {
            browserToplevel.activate();
        }
    }

    function formatCityName(cityName) {
        return cityName.trim().split(/\s+/).join('+');
    }

    Component.onCompleted: {
        if (!root.gpsActive) return;
        console.info("[WeatherService] Starting the GPS service.");
        positionSource.start();
    }

    Process {
        id: fetcher
        command: ["bash", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0) {
                    root.getOpenMeteoData();
                    return;
                }
                try {
                    const parsedData = JSON.parse(text);
                    if (!parsedData?.current) {
                        root.getOpenMeteoData();
                        return;
                    }
                    root.refineData(parsedData);
                } catch (e) {
                    root.getOpenMeteoData();
                }
            }
        }
    }

    Process {
        id: openMeteoFetcher
        command: ["bash", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0) return;
                try {
                    const parsed = JSON.parse(text);
                    if (parsed?.weather?.current) {
                        root.refineOpenMeteoData(parsed.weather, parsed.city);
                    }
                } catch (e) {
                    console.error(`[WeatherService] Open-Meteo error: ${e.message}`);
                }
            }
        }
    }

    PositionSource {
        id: positionSource
        updateInterval: root.fetchInterval

        onPositionChanged: {
            // update the location if the given location is valid
            // if it fails getting the location, use the last valid location
            if (position.latitudeValid && position.longitudeValid) {
                root.location.lat = position.coordinate.latitude;
                root.location.long = position.coordinate.longitude;
                root.location.valid = true;
                // console.info(`📍 Location: ${position.coordinate.latitude}, ${position.coordinate.longitude}`);
                root.getData();
                // if can't get initialized with valid location deactivate the GPS
            } else {
                root.gpsActive = root.location.valid ? true : false;
                console.error("[WeatherService] Failed to get the GPS location.");
            }
        }

        onValidityChanged: {
            if (!positionSource.valid) {
                positionSource.stop();
                root.location.valid = false;
                root.gpsActive = false;
                Quickshell.execDetached(["notify-send", Translation.tr("Weather Service"), Translation.tr("Cannot find a GPS service. Using the fallback method instead."), "-a", "Shell"]);
                console.error("[WeatherService] Could not aquire a valid backend plugin.");
            }
        }
    }

    Timer {
        running: !root.gpsActive
        repeat: true
        interval: root.fetchInterval
        triggeredOnStart: !root.gpsActive
        onTriggered: root.getData()
    }
}
