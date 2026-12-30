/// The 0.2.0 alert additions: geometry, zones, CAP lifecycle fields,
/// parameters, raw properties, verbatim text, the statewide query and the
/// zone client. All offline, against recorded fixtures.
library;

import 'dart:convert';

import 'package:sky_report/sky_report.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// `ak_area_alerts.json`, parsed with nothing filtered out.
List<WeatherAlert> allAkAlerts() => parseAlerts(
      fixtureJson('ak_area_alerts'),
      includeNonActual: true,
      includeCancels: true,
    );

WeatherAlert akAlert(String event) =>
    allAkAlerts().firstWhere((WeatherAlert a) => a.event == event);

/// A minimal alert feature for edge cases the recordings do not cover.
Map<String, dynamic> feature(
  Map<String, dynamic> properties, {
  Object? geometry,
  String? id,
}) =>
    <String, dynamic>{
      if (id != null) 'id': id,
      'type': 'Feature',
      'geometry': geometry,
      'properties': <String, dynamic>{
        'id': 'urn:oid:test',
        'event': 'Flood Warning',
        ...properties,
      },
    };

Map<String, dynamic> collection(List<Map<String, dynamic>> features) =>
    <String, dynamic>{'type': 'FeatureCollection', 'features': features};

NwsClient clientFor(FakeNws fake, {TestClock? clock, SkyCache? cache}) =>
    NwsClient(
      userAgent: 'sky_report-test/1.0 (test@example.gov)',
      httpClient: fake.client,
      cache: cache ?? SkyCache.memory(),
      clock: (clock ?? TestClock(recordedAt)).call,
      retryDelay: Duration.zero,
    );

void main() {
  group('0.1.0 compatibility', () {
    // alerts_v010_golden.json is what 0.1.0's parseAlerts produced for
    // every alert fixture, captured before any 0.2.0 change.
    final golden = fixtureJson('alerts_v010_golden');

    test('every 0.1.0 field parses exactly as before', () {
      for (final name in golden.keys) {
        final expected =
            (golden[name] as List<dynamic>).cast<Map<String, dynamic>>();
        final actual = parseAlerts(
          fixtureJson(name),
          includeNonActual: true,
          includeCancels: true,
        );
        expect(actual, hasLength(expected.length), reason: name);
        for (var i = 0; i < expected.length; i++) {
          final json = actual[i].toJson();
          for (final key in expected[i].keys) {
            expect(json[key], expected[i][key], reason: '$name[$i].$key');
          }
        }
      }
    });

    test('by default only the Test message is dropped from them', () {
      // mixed_alerts has eight messages; one is NWS's routine "Test
      // Message" with status Test. Nothing in the 0.1.0 fixtures is a
      // Cancel.
      for (final name in golden.keys) {
        final all = parseAlerts(fixtureJson(name),
            includeNonActual: true, includeCancels: true);
        final kept = parseAlerts(fixtureJson(name));
        expect(
          kept.map((WeatherAlert a) => a.id),
          all
              .where((WeatherAlert a) => a.status == AlertStatus.actual)
              .map((WeatherAlert a) => a.id),
          reason: name,
        );
      }
      expect(parseAlerts(fixtureJson('mixed_alerts')), hasLength(7));
    });

    test('0.1.0 cached JSON still decodes, with defaults for new fields', () {
      final old = (golden['mixed_alerts'] as List<dynamic>).first
          as Map<String, dynamic>;
      final alert = WeatherAlert.fromJson(old);

      expect(alert.event, 'Blizzard Warning');
      expect(alert.sent, isNull);
      expect(alert.url, isNull);
      expect(alert.messageType, AlertMessageType.unknown);
      expect(alert.status, AlertStatus.unknown);
      expect(alert.response, AlertResponse.unknown);
      expect(alert.references, isEmpty);
      expect(alert.affectedZones, isEmpty);
      expect(alert.parameters, isEmpty);
      expect(alert.geometry, isNull);
      expect(alert.raw, isNull);
    });

    test('the 0.1.0 const constructor still compiles and compares', () {
      const a = WeatherAlert(
        id: 'a',
        event: 'Flood Warning',
        severity: AlertSeverity.severe,
        urgency: AlertUrgency.expected,
        certainty: AlertCertainty.likely,
      );
      const b = WeatherAlert(
        id: 'a',
        event: 'Flood Warning',
        severity: AlertSeverity.severe,
        urgency: AlertUrgency.expected,
        certainty: AlertCertainty.likely,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('geometry', () {
    test('a Polygon alert keeps its outline, in lat/lon order', () {
      // A real Flash Flood Warning (Monterey County, CA). GeoJSON sends
      // [-121.47, 35.92]; that is lon, lat.
      final geometry = akAlert('Flash Flood Warning').geometry!;

      expect(geometry.type, GeoAreaType.polygon);
      expect(geometry.polygons, hasLength(1));
      final outer = geometry.polygons.single.outer;
      expect(outer, hasLength(18));
      expect(outer.first, const GeoPoint(35.92, -121.47));
      expect(outer.first.lat, 35.92);
      expect(outer.first.lon, -121.47);
      // GeoJSON rings are closed.
      expect(outer.last, outer.first);
      expect(geometry.polygons.single.holes, isEmpty);
    });

    test('a zone-only alert has null geometry', () {
      final blizzard = akAlert('Blizzard Warning');
      expect(blizzard.geometry, isNull);
      expect(blizzard.affectedZoneIds, <String>['AKZ795']);
    });

    test('a MultiPolygon zone parses every part', () {
      // AKZ795, the Pribilof Islands: four islands, four polygons.
      final zone =
          parseZone(fixtureJson('zone_forecast_AKZ795'), type: 'forecast');
      final geometry = zone.geometry!;

      expect(geometry.type, GeoAreaType.multiPolygon);
      expect(geometry.polygons, hasLength(4));
      expect(geometry.polygons.first.outer.first,
          const GeoPoint(57.244071, -170.117419));
      for (final polygon in geometry.polygons) {
        expect(polygon.outer.first, polygon.outer.last);
        expect(polygon.outer.first.lat, inInclusiveRange(56, 58));
        expect(polygon.outer.first.lon, inInclusiveRange(-171, -169));
      }
    });

    test('a MultiPolygon on an alert, with a hole', () {
      final alerts = parseAlerts(collection(<Map<String, dynamic>>[
        feature(<String, dynamic>{}, geometry: <String, dynamic>{
          'type': 'MultiPolygon',
          'coordinates': <dynamic>[
            <dynamic>[
              <dynamic>[
                <num>[-150, 60], <num>[-149, 60], <num>[-149, 61], //
                <num>[-150, 60],
              ],
              <dynamic>[
                <num>[-149.8, 60.2], <num>[-149.5, 60.2], //
                <num>[-149.5, 60.5], <num>[-149.8, 60.2],
              ],
            ],
            <dynamic>[
              <dynamic>[
                // A third (altitude) value is ignored.
                <num>[-140, 59, 12], <num>[-139, 59, 12], //
                <num>[-139, 58, 12], <num>[-140, 59, 12],
              ],
            ],
          ],
        }),
      ]));
      final geometry = alerts.single.geometry!;

      expect(geometry.type, GeoAreaType.multiPolygon);
      expect(geometry.polygons, hasLength(2));
      expect(geometry.polygons[0].holes, hasLength(1));
      expect(geometry.polygons[0].holes.single.first,
          const GeoPoint(60.2, -149.8));
      expect(geometry.polygons[1].outer.first, const GeoPoint(59, -140));
    });

    test('null, unknown types and empty coordinates give null', () {
      expect(GeoArea.fromGeoJson(null), isNull);
      expect(
          GeoArea.fromGeoJson(<String, dynamic>{
            'type': 'Point',
            'coordinates': <num>[-150, 60],
          }),
          isNull);
      expect(
          GeoArea.fromGeoJson(<String, dynamic>{
            'type': 'Polygon',
            'coordinates': <dynamic>[<dynamic>[]],
          }),
          isNull);
      expect(
          GeoArea.fromGeoJson(<String, dynamic>{
            'type': 'Polygon',
            'coordinates': <dynamic>[
              <dynamic>[
                'bad',
                <num>[1]
              ],
            ],
          }),
          isNull);
    });

    test('an empty area writes empty coordinates rather than throwing', () {
      expect(
          const GeoArea(type: GeoAreaType.polygon, polygons: <GeoPolygon>[])
              .toGeoJson()['coordinates'],
          isEmpty);
    });

    test('round-trips through GeoJSON', () {
      final zone =
          parseZone(fixtureJson('zone_forecast_AKZ795'), type: 'forecast');
      final again = GeoArea.fromGeoJson(
          jsonDecode(jsonEncode(zone.geometry!.toGeoJson())));
      expect(again, zone.geometry);
    });
  });

  group('zones', () {
    test('zone ids come from the last segment of affectedZones', () {
      final ashfall = akAlert('Ashfall Advisory');

      expect(ashfall.affectedZoneIds, <String>['HIZ051', 'HIZ052']);
      expect(ashfall.affectedZones.first.type, 'forecast');
      expect(ashfall.ugcCodes, <String>['HIZ051', 'HIZ052']);
      expect(ashfall.sameCodes, <String>['015001']);
    });

    test('county zones keep their type', () {
      // Flash flood warnings list county zones, not forecast zones, and
      // fetching one needs the right type in the path.
      final flood = akAlert('Flash Flood Warning');
      expect(flood.affectedZones.single,
          const NwsZoneRef(type: 'county', id: 'CAC053'));
      expect(flood.affectedZones.single.url().toString(),
          'https://api.weather.gov/zones/county/CAC053');
    });

    test('NwsZoneRef.fromUrl rejects anything that is not a zone URL', () {
      expect(
          NwsZoneRef.fromUrl('https://api.weather.gov/zones/forecast/AKZ795'),
          const NwsZoneRef(type: 'forecast', id: 'AKZ795'));
      expect(NwsZoneRef.fromUrl('https://api.weather.gov/points/1,2'), isNull);
      expect(NwsZoneRef.fromUrl('AKZ795'), isNull);
      expect(NwsZoneRef.fromUrl(null), isNull);
    });

    test('points carry the forecast and county zone', () {
      final points = parsePoints(fixtureJson('zone_AKZ795_points'));
      expect(points.forecastZone,
          const NwsZoneRef(type: 'forecast', id: 'AKZ795'));
      expect(points.countyZone, const NwsZoneRef(type: 'county', id: 'AKC016'));

      // And they match the zone the Blizzard Warning names, which is the
      // whole point: a saved place is matched without an address.
      expect(akAlert('Blizzard Warning').affectedZoneIds,
          contains(points.forecastZone!.id));

      final fairbanks = parsePoints(fixtureJson('fairbanks_points'));
      expect(fairbanks.forecastZone!.id, 'AKZ844');
      expect(fairbanks.countyZone!.id, 'AKC090');
    });

    test('PointsData zones survive JSON, and 0.1.0 JSON still reads', () {
      final points = parsePoints(fixtureJson('zone_AKZ795_points'));
      final again = PointsData.fromJson(
          jsonDecode(jsonEncode(points.toJson())) as Map<String, dynamic>);
      expect(again.forecastZone, points.forecastZone);
      expect(again.countyZone, points.countyZone);

      final old = points.toJson()
        ..remove('forecastZone')
        ..remove('countyZone');
      final fromOld = PointsData.fromJson(old);
      expect(fromOld.forecastZone, isNull);
      expect(fromOld.gridId, points.gridId);
    });

    test('parseZone reads name and state', () {
      final zone =
          parseZone(fixtureJson('zone_forecast_AKZ795'), type: 'forecast');
      expect(zone.id, 'AKZ795');
      expect(zone.type, 'forecast');
      expect(zone.name, 'Pribilof Islands');
      expect(zone.state, 'AK');
      expect(
          NwsZone.fromJson(
              jsonDecode(jsonEncode(zone.toJson())) as Map<String, dynamic>),
          zone);
    });

    test('a zone payload with no properties is a ParseError', () {
      expect(() => parseZone(<String, dynamic>{}, type: 'forecast'),
          throwsA(isA<ParseError>()));
    });
  });

  group('sent and url', () {
    test('sent is the CAP sent time in UTC', () {
      final blizzard = akAlert('Blizzard Warning');
      // 2026-12-30T03:47:00-09:00
      expect(blizzard.sent, DateTime.utc(2026, 12, 30, 12, 47));
      expect(blizzard.sent!.isUtc, isTrue);
    });

    test('sent falls back to effective', () {
      final alert = parseAlerts(collection(<Map<String, dynamic>>[
        feature(<String, dynamic>{'effective': '2026-12-30T10:00:00-09:00'}),
      ])).single;
      expect(alert.sent, DateTime.utc(2026, 12, 30, 19));
    });

    test('url is the alert on api.weather.gov; id stays the urn', () {
      final blizzard = akAlert('Blizzard Warning');
      expect(blizzard.id,
          'urn:oid:2.49.0.1.840.0.813e29dd2af8866ab02211c04b9b748e8b035ab1.001.2');
      expect(
          blizzard.url,
          Uri.parse('https://api.weather.gov/alerts/'
              'urn:oid:2.49.0.1.840.0.813e29dd2af8866ab02211c04b9b748e8b035ab1.001.2'));
      expect(blizzard.web, Uri.parse('http://www.weather.gov'));
      expect(blizzard.sender, 'w-nws.webmaster@noaa.gov');
    });

    test('url falls back to the feature id, and ignores non-URLs', () {
      final alerts = parseAlerts(collection(<Map<String, dynamic>>[
        feature(<String, dynamic>{}, id: 'https://api.weather.gov/alerts/x'),
        feature(<String, dynamic>{'@id': 'not a url'}),
      ]));
      expect(alerts.map((WeatherAlert a) => a.url?.toString()),
          containsAll(<String?>['https://api.weather.gov/alerts/x', null]));
    });
  });

  group('lifecycle and filtering', () {
    test('Cancel and Test are dropped by default', () {
      final events = parseAlerts(fixtureJson('ak_area_alerts'))
          .map((WeatherAlert a) => a.event)
          .toList();

      expect(events, hasLength(5));
      expect(events, isNot(contains('Test Message')));
      expect(events, isNot(contains('Winter Storm Warning')));
    });

    test('each flag brings back its own kind', () {
      final body = fixtureJson('ak_area_alerts');
      final withCancels = parseAlerts(body, includeCancels: true);
      final withTests = parseAlerts(body, includeNonActual: true);

      expect(withCancels, hasLength(6));
      expect(
          withCancels
              .where((WeatherAlert a) => a.event == 'Winter Storm Warning')
              .single
              .messageType,
          AlertMessageType.cancel);
      expect(withTests, hasLength(6));
      expect(
          withTests
              .where((WeatherAlert a) => a.event == 'Test Message')
              .single
              .status,
          AlertStatus.test);
      expect(allAkAlerts(), hasLength(7));
    });

    test('Exercise, System and Draft are dropped too', () {
      final body = collection(<Map<String, dynamic>>[
        for (final status in <String>['Exercise', 'System', 'Draft', 'Actual'])
          feature(<String, dynamic>{'id': status, 'status': status}),
      ]);
      expect(
          parseAlerts(body).map((WeatherAlert a) => a.id), <String>['Actual']);
      expect(
          parseAlerts(body, includeNonActual: true)
              .map((WeatherAlert a) => a.status)
              .toSet(),
          <AlertStatus>{
            AlertStatus.exercise,
            AlertStatus.system,
            AlertStatus.draft,
            AlertStatus.actual,
          });
    });

    test('a missing or unrecognised status is kept, not dropped', () {
      // Wrongly hiding a real warning is worse than showing an odd one.
      final alerts = parseAlerts(collection(<Map<String, dynamic>>[
        feature(<String, dynamic>{'id': 'none'}),
        feature(<String, dynamic>{'id': 'odd', 'status': 'Bogus'}),
      ]));
      expect(alerts, hasLength(2));
      expect(alerts.every((WeatherAlert a) => a.status == AlertStatus.unknown),
          isTrue);
    });

    test('updates carry their references', () {
      final advisory = akAlert('Winter Weather Advisory');

      expect(advisory.messageType, AlertMessageType.update);
      expect(advisory.status, AlertStatus.actual);
      expect(advisory.references, hasLength(2));
      final first = advisory.references.first;
      expect(first.identifier,
          'urn:oid:2.49.0.1.840.0.78afdf2148941c906db112ac047e12eff7c7e54b.003.1');
      expect(first.sender, 'w-nws.webmaster@noaa.gov');
      expect(first.sent, DateTime.utc(2026, 12, 29, 20, 43));
      expect(first.url.toString(), endsWith(first.identifier));
    });

    test('a cancel references what it cancels', () {
      final cancel = akAlert('Winter Storm Warning');
      expect(cancel.messageType, AlertMessageType.cancel);
      expect(cancel.response, AlertResponse.allClear);
      expect(cancel.references.single.identifier,
          'urn:oid:2.49.0.1.840.0.f4f21020c047c555874dbb11211ca2a1e0a07bb7.002.1');
    });

    test('a new alert has no references', () {
      final blizzard = akAlert('Blizzard Warning');
      expect(blizzard.messageType, AlertMessageType.alert);
      expect(blizzard.references, isEmpty);
    });
  });

  group('CAP fields and parameters', () {
    test('category, response and eventCode', () {
      final blizzard = akAlert('Blizzard Warning');
      expect(blizzard.category, AlertCategory.met);
      expect(blizzard.response, AlertResponse.prepare);
      expect(blizzard.eventCode, <String, List<String>>{
        'SAME': <String>['BZW'],
        'NationalWeatherService': <String>['BZW'],
      });

      expect(akAlert('Flash Flood Warning').response, AlertResponse.avoid);
      // The Test Message sends the literal CAP value "None".
      expect(akAlert('Test Message').response, AlertResponse.none);
    });

    test('every CAP response value parses', () {
      expect(AlertResponse.parse('Evacuate'), AlertResponse.evacuate);
      expect(AlertResponse.parse('Shelter'), AlertResponse.shelter);
      expect(AlertResponse.parse('Execute'), AlertResponse.execute);
      expect(AlertResponse.parse('Monitor'), AlertResponse.monitor);
      expect(AlertResponse.parse('Assess'), AlertResponse.assess);
      expect(AlertResponse.parse('AllClear'), AlertResponse.allClear);
      expect(AlertResponse.parse('Bogus'), AlertResponse.unknown);
      expect(AlertCategory.parse('CBRNE'), AlertCategory.cbrne);
    });

    test('VTEC and BLOCKCHANNEL', () {
      final blizzard = akAlert('Blizzard Warning');
      expect(blizzard.vtec,
          <String>['/O.NEW.PAFC.BZ.W.0019.261231T1000Z-270101T1000Z/']);
      expect(blizzard.blockChannels, <String>['EAS', 'NWEM', 'CMAS']);
      expect(blizzard.weaHandling, isEmpty);
      expect(blizzard.parameters['NWSheadline'], <String>[
        'BLIZZARD WARNING IN EFFECT FROM 1 AM THURSDAY TO 1 AM AKST FRIDAY',
      ]);
    });

    test('WEAHandling on a warning that does not block CMAS', () {
      // This one could have gone to phones as a Wireless Emergency Alert:
      // CMAS is not blocked and it is flagged Imminent Threat.
      final flood = akAlert('Flash Flood Warning');
      expect(flood.blockChannels, <String>['EAS', 'NWEM']);
      expect(flood.blockChannels, isNot(contains('CMAS')));
      expect(flood.weaHandling, <String>['Imminent Threat']);
      expect(flood.parameters['CMAMtext'], isNotNull);
    });

    test('parameters are read-only', () {
      final blizzard = akAlert('Blizzard Warning');
      expect(() => blizzard.parameters['VTEC'] = <String>[],
          throwsUnsupportedError);
      expect(() => blizzard.vtec.add('x'), throwsUnsupportedError);
      expect(() => blizzard.raw!['event'] = 'x', throwsUnsupportedError);
    });
  });

  group('raw', () {
    test('raw is every property exactly as sent', () {
      final body = fixtureJson('ak_area_alerts');
      final byId = <String, Map<String, dynamic>>{
        for (final f
            in (body['features'] as List<dynamic>).cast<Map<String, dynamic>>())
          (f['properties'] as Map<String, dynamic>)['id'] as String:
              f['properties'] as Map<String, dynamic>,
      };
      for (final alert in allAkAlerts()) {
        expect(alert.raw, byId[alert.id], reason: alert.event);
      }
      // Including fields the typed model does not carry.
      expect(akAlert('Blizzard Warning').raw!['@type'], 'wx:Alert');
      expect(akAlert('Blizzard Warning').raw!['code'], 'IPAWSv1.0');
    });

    test('raw is read-only all the way down, and detached from the cache',
        () async {
      final client = clientFor(FakeNws('fairbanks'));
      final first = (await client.alertsForArea('AK')).value.first;
      final parameters = first.raw!['parameters'] as Map<String, dynamic>;

      expect(() => parameters['VTEC'] = <String>['tampered'],
          throwsUnsupportedError);
      expect(() => (parameters['VTEC'] as List<dynamic>).add('tampered'),
          throwsUnsupportedError);

      // The second read comes from the cache and is untouched.
      final again = (await client.alertsForArea('AK')).value.first;
      expect(again.raw, first.raw);

      // Decoded from JSON, raw is read-only too.
      final decoded = WeatherAlert.fromJson(
          jsonDecode(jsonEncode(first.toJson())) as Map<String, dynamic>);
      expect(() => (decoded.raw!['geocode'] as Map<String, dynamic>)['UGC'] = 1,
          throwsUnsupportedError);
    });

    test('every alert round-trips through toJson/fromJson', () {
      for (final alert in allAkAlerts()) {
        final decoded = WeatherAlert.fromJson(
            jsonDecode(jsonEncode(alert.toJson())) as Map<String, dynamic>);
        expect(decoded, alert, reason: alert.event);
        expect(decoded.hashCode, alert.hashCode, reason: alert.event);
        expect(decoded.raw, alert.raw);
        expect(decoded.geometry, alert.geometry);
      }
    });

    test('a WeatherResult holding them round-trips too', () {
      final result = WeatherResult(
        status: WeatherStatus.fresh,
        fetchedAt: recordedAt,
        alerts: allAkAlerts(),
      );
      final decoded = WeatherResult.fromJson(
          jsonDecode(jsonEncode(result.toJson())) as Map<String, dynamic>);
      expect(decoded.alerts, result.alerts);
    });
  });

  group('verbatim text', () {
    test('NWS hard wraps and paragraph breaks are kept', () {
      final blizzard = akAlert('Blizzard Warning');
      final sent = (fixtureJson('ak_area_alerts')['features'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map((Map<String, dynamic> f) =>
              f['properties'] as Map<String, dynamic>)
          .firstWhere((Map<String, dynamic> p) => p['id'] == blizzard.id);

      expect(blizzard.description, sent['description']);
      expect(blizzard.instruction, sent['instruction']);
      expect(blizzard.headline, sent['headline']);
      expect(
          blizzard.description,
          startsWith('* WHAT...Blizzard conditions expected. Total snow '
              'accumulations\nbetween 5 and 8 inches.'));
      expect(blizzard.description, contains('\n\n* WHERE...'));
    });

    test('double spaces in the original are kept', () {
      // The real Sitka Wind Advisory has two spaces after a full stop.
      expect(akAlert('Wind Advisory').description,
          contains('into the Gulf.  Sustained winds'));
    });

    test('leading and trailing whitespace are kept; blank is null', () {
      const text = '  Line one wraps\nhere.\n\n  Indented   gap.\n';
      final alert = parseAlerts(collection(<Map<String, dynamic>>[
        feature(<String, dynamic>{
          'description': text,
          'instruction': '\n\t ',
          'headline': ' HEADLINE ',
        }),
      ])).single;

      expect(alert.description, text);
      expect(alert.headline, ' HEADLINE ');
      expect(alert.instruction, isNull);
    });
  });

  group('statewide query', () {
    test('requests ?area=AK and caches under alerts:area:AK', () async {
      final fake = FakeNws('fairbanks');
      final cache = SkyCache.memory();
      final client = clientFor(fake, cache: cache);

      final result = await client.alertsForArea(' ak ');

      final request = fake.firstFor('/alerts/active')!;
      expect(request.url.path, '/alerts/active');
      expect(request.url.queryParameters, <String, String>{'area': 'AK'});
      expect(result.value, hasLength(5));

      final entry = await cache.get('alerts:area:AK');
      expect(entry, isNotNull);
      expect(entry!.freshFor, kAlertsTtl);
    });

    test('is cached separately from point alerts', () async {
      final fake = FakeNws('fairbanks');
      final cache = SkyCache.memory();
      final client = clientFor(fake, cache: cache);
      final fairbanks = SkyLocation(lat: 64.84, lon: -147.72);

      final point = await client.alerts(fairbanks);
      final area = await client.alertsForArea('AK');
      await client.alertsForArea('AK');

      expect(point.value, isEmpty);
      expect(area.value, isNotEmpty);
      expect(fake.countFor('/alerts/active'), 2);
      expect(await cache.get('alerts:64.84,-147.72'), isNotNull);
    });

    test('refetches after kAlertsTtl', () async {
      final fake = FakeNws('fairbanks');
      final clock = TestClock(recordedAt);
      final client = clientFor(fake, clock: clock);

      await client.alertsForArea('AK');
      clock.advance(kAlertsTtl + const Duration(seconds: 1));
      await client.alertsForArea('AK');

      expect(fake.countFor('/alerts/active'), 2);
    });

    test('filter flags apply to the cached payload', () async {
      final client = clientFor(FakeNws('fairbanks'));
      expect((await client.alertsForArea('AK')).value, hasLength(5));
      expect(
          (await client.alertsForArea('AK',
                  includeCancels: true, includeNonActual: true))
              .value,
          hasLength(7));
    });

    test('a malformed area is rejected before any request', () {
      final fake = FakeNws('fairbanks');
      final client = clientFor(fake);
      for (final bad in <String>['', 'Alaska', 'A', 'A1']) {
        expect(() => client.alertsForArea(bad), throwsArgumentError,
            reason: bad);
      }
      expect(fake.requests, isEmpty);
    });

    test('Sky.alertsForArea degrades rather than throwing', () async {
      final fake = FakeNws('fairbanks');
      final clock = TestClock(recordedAt);
      final sky = Sky(
        userAgent: 'sky_report-test/1.0 (test@example.gov)',
        httpClient: fake.client,
        clock: clock.call,
        retryDelay: Duration.zero,
      );

      final fresh = await sky.alertsForArea('AK');
      expect(fresh.status, WeatherStatus.fresh);
      expect(fresh.alerts, hasLength(5));
      expect(fresh.alerts.first.severity, AlertSeverity.extreme);

      fake.offline = true;
      clock.advance(const Duration(hours: 1));
      final stale = await sky.alertsForArea('AK');
      expect(stale.status, WeatherStatus.stale);
      expect(stale.fetchedAt, recordedAt);
      expect(stale.alerts, fresh.alerts);

      clock.advance(const Duration(hours: 12));
      final gone = await sky.alertsForArea('AK');
      expect(gone.status, WeatherStatus.unavailable);
      expect(gone.error, isA<NetworkError>());
    });
  });

  group('zone client', () {
    test('fetches, parses and caches a zone for kZoneTtl', () async {
      final fake = FakeNws('fairbanks');
      final cache = SkyCache.memory();
      final clock = TestClock(recordedAt);
      final client = clientFor(fake, cache: cache, clock: clock);

      final zone = await client.zone('akz795');

      expect(fake.firstFor('/zones/')!.url.path, '/zones/forecast/AKZ795');
      expect(zone.value.name, 'Pribilof Islands');
      expect(zone.value.geometry!.type, GeoAreaType.multiPolygon);
      expect(zone.fromCache, isFalse);

      final entry = await cache.get('zone:forecast:AKZ795');
      expect(entry!.freshFor, kZoneTtl);
      expect(kZoneTtl, kPointsTtl);

      // Six days on, still served from cache with no request.
      clock.advance(const Duration(days: 6));
      final again = await client.zone('AKZ795');
      expect(again.value, zone.value);
      expect(again.retrievedAt, recordedAt);
      expect(fake.countFor('/zones/'), 1);

      // Past seven days, fetched again.
      clock.advance(const Duration(days: 2));
      await client.zone('AKZ795');
      expect(fake.countFor('/zones/'), 2);
    });

    test('zone type is part of the path and the cache key', () async {
      final fake = FakeNws('fairbanks');
      final cache = SkyCache.memory();
      final client = clientFor(fake, cache: cache);

      // No county fixture is recorded, so this is the fake's 404.
      await expectLater(client.zone('AKC016', type: 'county'),
          throwsA(isA<HttpStatusError>()));
      expect(fake.firstFor('/zones/')!.url.path, '/zones/county/AKC016');
      expect(await cache.get('zone:county:AKC016'), isNull);
    });

    test('a bad id or type is rejected before any request', () {
      final fake = FakeNws('fairbanks');
      final client = clientFor(fake);

      expect(() => client.zone('AK795'), throwsArgumentError);
      expect(() => client.zone('../points/1,2'), throwsArgumentError);
      expect(() => client.zone('AKZ795', type: 'nope'), throwsArgumentError);
      expect(fake.requests, isEmpty);
    });

    test('Sky.client shares the cache with Sky', () async {
      final fake = FakeNws('fairbanks');
      final sky = Sky(
        userAgent: 'sky_report-test/1.0 (test@example.gov)',
        httpClient: fake.client,
        clock: TestClock(recordedAt).call,
        retryDelay: Duration.zero,
      );

      await sky.client.zone('AKZ795');
      await sky.client.zone('AKZ795');
      expect(fake.countFor('/zones/'), 1);
    });
  });

  group('recorded statewide feed', () {
    test('the live AK snapshot parses in full', () {
      // ak_area_alerts_live.json is /alerts/active?area=AK exactly as
      // recorded, untouched.
      final body = fixtureJson('ak_area_alerts_live');
      final features = body['features'] as List<dynamic>;
      final alerts =
          parseAlerts(body, includeNonActual: true, includeCancels: true);

      expect(alerts, hasLength(features.length));
      for (final alert in alerts) {
        expect(alert.url!.host, 'api.weather.gov');
        expect(alert.sent, isNotNull);
        expect(alert.affectedZoneIds, isNotEmpty);
        expect(alert.raw, isNotNull);
      }
    });
  });
}
