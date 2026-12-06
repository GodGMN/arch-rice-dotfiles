.pragma library

function dateKey(date) {
    return date.getFullYear() + "-" + String(date.getMonth() + 1).padStart(2, "0")
        + "-" + String(date.getDate()).padStart(2, "0");
}

function compact(value) {
    if (value >= 1e9) return (value / 1e9).toFixed(1).replace(/\.0$/, "") + "B";
    if (value >= 1e6) return (value / 1e6).toFixed(1).replace(/\.0$/, "") + "M";
    if (value >= 1e3) return (value / 1e3).toFixed(1).replace(/\.0$/, "") + "K";
    return String(Math.round(value));
}

// isBranded(label) → true for providers with their own colour (Brand.qml):
// each of those gets a band, so a small one like Gemini keeps its blue
// instead of sinking into Other. Without it, the three largest get bands.
function chart(data, now, isBranded) {
    var providers = data ? data.providers.slice().sort(function(a, b) { return b.tokens - a.tokens; }) : [];
    var own = providers.filter(function(p, i) {
        return p.tokens > 0 && (isBranded ? isBranded(p.label) : i < 3);
    });
    var series = own.map(function(p) { return { id: p.provider, label: p.label }; });
    if (providers.length > own.length) series.push({ id: "__other__", label: "Other" });
    var byDate = {};
    if (data) data.days.forEach(function(day) { byDate[day.date] = day; });
    var days = [], total = 0, peak = 0;
    for (var i = 29; i >= 0; i--) {
        var date = new Date(now);
        date.setDate(date.getDate() - i);
        var key = dateKey(date);
        var values = series.map(function() { return 0; });
        var slices = byDate[key] ? byDate[key].providers || [] : [];
        slices.forEach(function(slice) {
            var index = series.findIndex(function(p) { return p.id === slice.provider; });
            if (index < 0) index = series.findIndex(function(p) { return p.id === "__other__"; });
            if (index >= 0 && typeof slice.tokens === "number" && isFinite(slice.tokens))
                values[index] += Math.max(0, slice.tokens);
        });
        var sum = values.reduce(function(a, b) { return a + b; }, 0);
        total += sum;
        peak = Math.max(peak, sum);
        days.push({ date: key, values: values, total: sum });
    }
    return { days: days, series: series, total: total, peak: peak };
}
