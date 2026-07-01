import XCTest
@testable import HueLensCore

final class DecoderTests: XCTestCase {
    // MARK: - Motion sensor

    func testMotionSensorDecoding() throws {
        let data = try fixture("motion_sensor")
        let sensor = try JSONDecoder.hue.decode(HueMotionResource.self, from: data)

        XCTAssertEqual(sensor.id.uuidString.lowercased(), "11111111-0000-0000-0000-000000000001")
        XCTAssertEqual(sensor.idV1, "/sensors/1")
        XCTAssertEqual(sensor.owner?.rtype, .device)
        XCTAssertEqual(sensor.enabled, true)
        XCTAssertEqual(sensor.motion?.motion, false)
        XCTAssertEqual(sensor.motion?.motionValid, true)
        XCTAssertEqual(sensor.sensitivity?.sensitivity, 2)
        XCTAssertEqual(sensor.sensitivity?.sensitivityMax, 4)
    }

    // MARK: - Light

    func testLightDecoding() throws {
        let data = try fixture("light")
        let light = try JSONDecoder.hue.decode(HueLightResource.self, from: data)

        XCTAssertEqual(light.id.uuidString.lowercased(), "33333333-0000-0000-0000-000000000003")
        XCTAssertEqual(light.on?.on, true)
        XCTAssertEqual(light.dimming?.brightness, 80.0)
        XCTAssertEqual(light.colorTemperature?.mirek, 366)
        XCTAssertEqual(light.colorTemperature?.mirekValid, true)
        XCTAssertNotNil(light.color?.gamut)
        XCTAssertEqual(light.mode, "normal")
    }

    func testColorTemperatureKelvinConversion() throws {
        let ct = HueColorTemperature(mirek: 366, mirekValid: true, mirekSchema: nil)
        XCTAssertEqual(ct.kelvin, 2732)
    }

    // MARK: - Resource type decoding

    func testUnknownResourceTypeFallback() throws {
        let json = #"{"type": "future_type_not_yet_known"}"#.data(using: .utf8)!
        struct Wrapper: Decodable { let type: HueResourceType }
        let w = try JSONDecoder.hue.decode(Wrapper.self, from: json)
        XCTAssertEqual(w.type, .unknown)
    }

    func testAllKnownResourceTypes() {
        let known: [String] = [
            "light", "grouped_light", "room", "zone", "bridge_home", "scene",
            "smart_scene", "motion", "temperature", "light_level", "button",
            "contact", "device", "device_power", "zigbee_connectivity", "behavior_instance",
        ]
        for raw in known {
            let type = HueResourceType(rawValue: raw)
            XCTAssertNotNil(type, "Expected \(raw) to be a known HueResourceType")
            XCTAssertNotEqual(type, .unknown, "\(raw) should not fall back to .unknown")
        }
    }

    // MARK: - Button events

    func testButtonEventDecoding() throws {
        let json = #"{"last_event": "short_release"}"#.data(using: .utf8)!
        struct Wrapper: Decodable { let lastEvent: HueButtonEvent; enum CodingKeys: String, CodingKey { case lastEvent = "last_event" } }
        let w = try JSONDecoder.hue.decode(Wrapper.self, from: json)
        XCTAssertEqual(w.lastEvent, .shortRelease)
    }

    // MARK: - Temperature conversion

    func testTemperatureConversion() {
        let state = HueTemperatureState(temperature: 2150, temperatureValid: true, temperatureReport: nil)
        XCTAssertEqual(state.celsius!, 21.5, accuracy: 0.01)
        XCTAssertEqual(state.fahrenheit!, 70.7, accuracy: 0.1)
    }

    // MARK: - Helpers

    private func fixture(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else {
            throw XCTSkip("Fixture \(name).json not found in bundle")
        }
        return try Data(contentsOf: url)
    }
}
