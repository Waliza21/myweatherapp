import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  final _searchCtr = TextEditingController(text: "Dhaka");
  bool _loading = false;
  String? _error;
  String? _resolvedCity;

  double? _tempC;
  double? _windKph;
  int? _wCode;
  String? _wText;

  double? _hi, _lo;
  List<_Hourly> _hourlies = [];
  List<_Daily> _dailies = [];

  //network

  Future<({String? city, double? lat, double? long})> geoLocation(
    String city,
  ) async {
    try {
      final url = Uri.parse(
        "https://geocoding-api.open-meteo.com/v1/search?name=$city&count=1&format=json",
      );

      final res = await http.get(url);
      print('response: ${res.body}');

      if (res.statusCode != 200) {
        throw Exception('Geocoding failed : ${res.statusCode}');
      }

      final deData = jsonDecode(res.body) as Map<String, dynamic>;
      final result = (deData['results'] as List?) ?? [];
      if (result.isEmpty) throw Exception("City not found");

      final m = result.first as Map<String, dynamic>;
      final lat = (m['latitude'] as num).toDouble();
      final long = (m['longitude'] as num).toDouble();
      final name = "${m['name']}, ${m['country']}";

      print("Lat: $lat, Long: $long, name: $name");
      return (city: name, lat: lat, long: long);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<void> _fetch(String city) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final getGeoData = await geoLocation(city);

      final url = Uri.parse(
        "https://api.open-meteo.com/v1/forecast?latitude=${getGeoData.lat}&longitude=${getGeoData.long}&daily=temperature_2m_max,temperature_2m_min,weather_code&hourly=temperature_2m,weather_code,wind_speed_10m&current=temperature_2m,wind_speed_10m,weather_code&timezone=auto",
      );

      final res = await http.get(url);
      print("get weather data: ${res.body}");
      if (res.statusCode != 200)
        throw Exception("Weather failed ${res.statusCode}");
      final deData = jsonDecode(res.body) as Map<String, dynamic>;

      final current = deData['current'] as Map<String, dynamic>;

      final tempC = (current['temperature_2m'] as num).toDouble();
      final windKph = (current['wind_speed_10m'] as num).toDouble();
      final wCode = (current['weather_code'] as num).toInt();
      final wText = current['weather_code'].toString();

      final hourly = deData['hourly'] as Map<String, dynamic>;
      final hTimes = List<String>.from(hourly['time'] as List);
      final hTemps = List<num>.from(hourly['temperature_2m'] as List);
      final hCodes = List<num>.from(hourly['weather_code'] as List);

      final outHourly = <_Hourly>[];

      for (var i = 0; i < hTimes.length; i++) {
        outHourly.add(
          _Hourly(
            DateTime.parse(hTimes[i]),
            (hTemps[i]).toDouble(),
            (hCodes[i]).toInt(),
          ),
        );
      }

      final daily = deData['daily'] as Map<String, dynamic>;
      final dTimes = List<String>.from(daily['time'] as List);
      final hi = List<num>.from(daily['temperature_2m_max'] as List);
      final lo = List<num>.from(daily['temperature_2m_min'] as List);
      final dCodes = List<num>.from(daily['weather_code'] as List);

      final outDaily = <_Daily>[];

      for (var i = 0; i < dTimes.length; i++) {
        outDaily.add(
          _Daily(
            DateTime.parse(dTimes[i]),
            (hi[i]).toDouble(),
            (lo[i]).toDouble(),
            (dCodes[i]).toInt(),
          ),
        );
      }

      setState(() {
        _resolvedCity = getGeoData.city;
        _tempC = tempC;
        _wCode = wCode;
        _wText = _codeToText(wCode);
        _windKph = windKph;
        _hourlies = outHourly;
        _dailies = outDaily;
      });
    } catch (e) {
      throw Exception(e.toString());
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  String _codeToText(int? c) {
    if (c == null) return "--";
    if (c == 0) return "Clear Sky";
    if ([1, 2, 3].contains(c)) return "Mainly clear";
    if ([45, 48].contains(c)) return "Fog";
    if ([51, 53, 55, 56, 57].contains(c)) return "Drizzle";
    if ([61, 63, 65, 66, 67].contains(c)) return "Rain";
    if ([71, 73, 75, 77].contains(c)) return "Snow";
    if ([80, 81, 82].contains(c)) return "Rain Showers";
    if ([85, 86].contains(c)) return "Snow Showers";
    if (c == 95) return "Thunderstorm";
    if (c == 96) return "Hail";
    return "Cloudy";
  }

  IconData _codeToIcon(int? c) {
    if (c == 0) return Icons.sunny;
    if ([1, 2, 3].contains(c)) return Icons.cloud_outlined;
    if ([45, 48].contains(c)) return Icons.foggy;
    if ([51, 53, 55, 56, 57].contains(c)) return Icons.grain_sharp;
    if ([61, 63, 65, 66, 67].contains(c)) return Icons.water_drop;
    if ([71, 73, 75, 77].contains(c)) return Icons.ac_unit;
    if ([80, 81, 82].contains(c)) return Icons.deblur_rounded;
    if ([85, 86].contains(c)) return Icons.snowing;
    if (c == 95) return Icons.thunderstorm;
    if (c == 96) return Icons.thunderstorm;
    return Icons.cloud;
  }

  @override
  void initState() {
    _fetch("Dhaka");
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _fetch(_searchCtr.text),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,

              colors: [Colors.blue, Colors.blueAccent, Colors.white70],
            ),
          ),
          child: ListView(
            children: [
              SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtr,
                      onSubmitted: (v) => _fetch(v),
                      style: TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: "Enter city (e.g.. Dhaka)",
                        labelStyle: TextStyle(color: Colors.white),

                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: Colors.white.withOpacity(0.5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _loading ? null : () => _fetch(_searchCtr.text),
                    child: Text("Go"),
                  ),
                ],
              ),
              const SizedBox(height: 1),
              if (_loading) const LinearProgressIndicator(),
              if (_error != null)
                Text(_error!, style: TextStyle(color: Colors.red)),

              const SizedBox(height: 8),
              Column(
                children: [
                  Text(
                    "MY LOCATION",
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _resolvedCity ?? 'Bangladesh',
                    style: TextStyle(fontSize: 20, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_tempC != null) ...[
                Center(
                  child: Text(
                    "${_tempC!.toStringAsFixed(0)}°C",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 96,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              if (_windKph != null)
                Card(
                  elevation: 0,
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      "Sunny conditions likely through today, Wind up to ${_windKph}km/h",
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              if (_hourlies.isNotEmpty)
                Card(
                  color: Colors.white,
                  child: SizedBox(
                    height: 112,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) {
                        final h = _hourlies[i];
                        final label = i == 0 ? "Now" : h.t.hour.toString();
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(label),
                            Icon(_codeToIcon(h.code)),
                            Text("${h.temp.toStringAsFixed(0)}°C"),
                          ],
                        );
                      },
                      itemCount: _hourlies.length,
                    ),
                  ),
                ),

              if (_dailies.isNotEmpty)
                Card(
                  color: Colors.white,
                  child: Column(
                    children: [
                      Text(
                        "10-Day Forecast",
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(
                        height: 112,
                        child: ListView.separated(
                          scrollDirection: Axis.vertical,
                          separatorBuilder:
                              (_, __) => const SizedBox(width: 12),
                          itemBuilder: (_, i) {
                            final d = _dailies[i];
                            final label =
                                i == 0
                                    ? "Today"
                                    : [
                                      'Mon',
                                      'Tue',
                                      'Wed',
                                      'Thu',
                                      'Fri',
                                      'Sat',
                                      'Sun',
                                    ][d.t.weekday - 1];
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(label),
                                SizedBox(width: 50),
                                Icon(_codeToIcon(d.code)),
                                SizedBox(width: 50),
                                Container(
                                  height: 8,
                                  width: 60,
                                  child: LinearProgressIndicator(
                                    minHeight: 8,
                                    value: ((d._hi - d._lo) / 50).clamp(
                                      0.0,
                                      1.0,
                                    ),
                                    color: Colors.orange,
                                    backgroundColor: Colors.transparent,
                                  ),
                                ),
                                SizedBox(width: 50),
                                Text(
                                  "${d._hi.toStringAsFixed(0)}°  ${d._lo.toStringAsFixed(0)}°",
                                ),
                              ],
                            );
                          },
                          itemCount: _dailies.length,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hourly {
  final DateTime t;
  final double temp;
  final int code;

  _Hourly(this.t, this.temp, this.code);
}

class _Daily {
  final DateTime t;
  final double _hi;
  final double _lo;
  final int code;

  _Daily(this.t, this._hi, this._lo, this.code);
}
