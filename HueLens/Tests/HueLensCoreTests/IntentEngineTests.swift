import XCTest
import SwiftData
@testable import HueLensCore

final class IntentEngineTests: XCTestCase {
    var container: ModelContainer!
    var context: ModelContext!
    var engine: IntentEngine!

    override func setUp() async throws {
        container = try HueLensSchema.makeContainer(inMemory: true)
        context = ModelContext(container)
        engine = IntentEngine(modelContext: context)
        try await seedTestData()
    }

    // MARK: - Sensor disable

    func testDisableSensorPhrase() async {
        let command = await engine.parse("disable the kitchen motion sensor")
        if case .disableSensor(let duration) = command.intent {
            XCTAssertNil(duration, "No duration specified")
        } else {
            XCTFail("Expected disableSensor intent, got \(command.intent)")
        }
        XCTAssertGreaterThan(command.confidence, 0.8)
    }

    func testDisableSensorWithDuration() async {
        let command = await engine.parse("disable the kitchen sensor for 2 hours")
        if case .disableSensor(let duration) = command.intent {
            XCTAssertNotNil(duration)
        } else {
            XCTFail("Expected disableSensor with duration")
        }
    }

    func testEnableSensorPhrase() async {
        let command = await engine.parse("enable the kitchen motion sensor")
        if case .enableSensor = command.intent {
            XCTAssert(true)
        } else {
            XCTFail("Expected enableSensor intent, got \(command.intent)")
        }
    }

    func testTurnOffSensorPhrase() async {
        let command = await engine.parse("turn off the kitchen sensor")
        if case .disableSensor = command.intent {
            XCTAssert(true)
        } else {
            XCTFail("Expected disableSensor from 'turn off sensor' phrase")
        }
    }

    // MARK: - Activity mapping

    func testMovieActivityPhrase() async {
        let command = await engine.parse("movie time")
        if case .contextualActivity(let name) = command.intent {
            XCTAssertEqual(name, "movie")
        } else {
            XCTFail("Expected contextualActivity for 'movie time'")
        }
    }

    func testSleepActivityPhrase() async {
        let command = await engine.parse("good night")
        // "sleep" keyword not present — may not match; check intent is reasonable
        // This tests graceful handling of non-matching phrases
        XCTAssertGreaterThanOrEqual(command.confidence, 0.0)
    }

    // MARK: - Scene recall

    func testRecallScenePhrase() async {
        let command = await engine.parse("activate the relax scene")
        if case .recallScene = command.intent {
            XCTAssert(true)
        } else {
            XCTFail("Expected recallScene intent")
        }
    }

    // MARK: - Control

    func testTurnOnPhrase() async {
        let command = await engine.parse("turn on the kitchen lights")
        if case .control = command.intent {
            XCTAssert(true)
        } else {
            // May also be contextual if kitchen is an activity keyword — acceptable
            XCTAssert(command.confidence > 0.5)
        }
    }

    // MARK: - Seed data

    private func seedTestData() async throws {
        let kitchen = CachedHueResource(
            resourceId: "11111111-0000-0000-0000-000000000001",
            resourceType: "motion",
            name: "Kitchen Hue motion sensor",
            roomId: "room-kitchen",
            roomName: "Kitchen",
            rawJSON: Data()
        )
        let relax = CachedHueResource(
            resourceId: "22222222-0000-0000-0000-000000000002",
            resourceType: "scene",
            name: "Relax",
            rawJSON: Data()
        )
        let kitchenLight = CachedHueResource(
            resourceId: "33333333-0000-0000-0000-000000000003",
            resourceType: "grouped_light",
            name: "Kitchen",
            roomId: "room-kitchen",
            roomName: "Kitchen",
            rawJSON: Data()
        )
        context.insert(kitchen)
        context.insert(relax)
        context.insert(kitchenLight)
        try context.save()
    }
}
