import XCTest

final class Flow: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    @MainActor func open(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-TaktUITest", "-AppleLanguages", "(uk)"] + extra
        app.launch()
        return app
    }
    @MainActor func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }
    @MainActor func text(_ app: XCUIApplication, _ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }
    @MainActor func tab(_ app: XCUIApplication, _ name: String) {
        let b = app.tabBars.buttons[name]
        XCTAssertTrue(b.waitForExistence(timeout: 10), name); b.tap()
    }

    /// Прокручує потроху, доки елемент не стане доступним для натискання.
    @MainActor func reach(_ app: XCUIApplication, _ e: XCUIElement) {
        for _ in 0..<10 where !(e.exists && e.isHittable) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        XCTAssertTrue(e.exists && e.isHittable, e.description)
    }

    /// Головний сценарій: жим 70 × 8/8/6 минулого разу, ціль третього підходу 70 × 7, факт 6.
    @MainActor func testWorkout() {
        let app = open(["-TaktMusic"])
        let start = app.buttons["start"]
        XCTAssertTrue(start.waitForExistence(timeout: 15)); XCTAssertTrue(start.isHittable, "Кнопка «Почати» видима без прокрутки"); shot("01 Сьогодні")
        start.tap()
        let complete = app.buttons["complete"]
        XCTAssertTrue(complete.waitForExistence(timeout: 10)); shot("02 Перший підхід")
        for _ in 0..<2 {
            complete.tap()
            XCTAssertTrue(app.staticTexts["rest"].waitForExistence(timeout: 5))
            app.buttons["Пропустити"].firstMatch.tap()
            XCTAssertTrue(complete.waitForExistence(timeout: 5))
        }
        XCTAssertTrue(text(app, "Минулого разу 70 × 6").exists); XCTAssertTrue(text(app, "Ціль 70 × 7").exists)
        let reps = app.textFields.matching(NSPredicate(format: "label == %@", "Повторення")).element(boundBy: 2)
        reps.tap(); XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5)); sleep(1)
        XCTAssertTrue(reps.isHittable, "Клавіатура не закриває активний рядок"); shot("03 Клавіатура")
        reps.typeText("6"); XCTAssertEqual(reps.value as? String, "6")
        app.buttons["Готово"].firstMatch.tap()
        XCTAssertTrue(complete.waitForExistence(timeout: 5)); complete.tap()
        XCTAssertTrue(app.staticTexts["rest"].waitForExistence(timeout: 5)); shot("04 Відпочинок і музика")
        app.buttons["Наступний трек"].firstMatch.tap()
        text(app, "Тестовий трек").tap()
        XCTAssertTrue(app.navigationBars["Музика"].waitForExistence(timeout: 5)); shot("05 Музика в тренуванні")
        app.navigationBars["Музика"].buttons["Готово"].tap()
        XCTAssertTrue(app.staticTexts["rest"].waitForExistence(timeout: 5), "Таймер не втрачено")
        app.buttons["Згорнути"].tap()
        let resume = app.buttons["resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5)); tab(app, "Вправи"); shot("06 Каталог під час тренування")
        XCTAssertTrue(resume.isHittable); resume.tap()
        app.buttons["Завершити"].tap()
        let save = app.buttons["save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5)); shot("07 Завершення")
        XCTAssertTrue(save.isHittable, "Збереження видно без прокрутки"); save.tap()
        XCTAssertTrue(app.navigationBars["Підсумок"].waitForExistence(timeout: 10)); shot("08 Підсумок")
        XCTAssertTrue(text(app, "±0 кг").exists, "8/8/6 проти 8/8/6")
    }
    @MainActor func testTabs() {
        let app = open(["-TaktMusic"])
        for (i, name) in ["Вправи", "Історія", "Музика", "Профіль"].enumerated() { tab(app, name); sleep(1); shot("1\(i) " + name) }
        tab(app, "Історія"); app.buttons["Календар"].tap(); sleep(2); shot("14 Календар після всіх вкладок")
        XCTAssertEqual(app.state, .runningForeground, "Календар відкрито")
    }
    @MainActor func testCalendar() {
        let app = open(["-TaktMusic"])
        tab(app, "Історія")
        app.buttons["Календар"].tap(); sleep(2); shot("15 Календар")
        XCTAssertEqual(app.state, .runningForeground, "Календар відкрито")
        XCTAssertTrue(app.buttons["Прогрес"].exists)
    }
    @MainActor func testProgress() {
        let app = open(["-TaktMusic"])
        tab(app, "Історія")
        app.buttons["Прогрес"].tap(); sleep(2); shot("16 Прогрес")
        app.swipeUp(); sleep(1); shot("17 Схема м’язів")
        XCTAssertEqual(app.state, .runningForeground, "Прогрес відкрито")
    }
    @MainActor func testTechnique() {
        let app = open(["-TaktMusic"])
        tab(app, "Вправи")
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5)); field.tap(); field.typeText("press banca")
        let bench = text(app, "Жим лежачи зі штангою")
        XCTAssertTrue(bench.waitForExistence(timeout: 5)); bench.tap(); sleep(2); shot("18 Техніка")
        XCTAssertTrue(text(app, "Найкращий підхід 70 × 8").waitForExistence(timeout: 5))
        app.swipeUp(); sleep(1); shot("18а Кроки"); app.swipeUp(); sleep(1); shot("18б М’язи")
    }
    /// Вибір групи дотиком до фігури звужує список, рівень рахується за чотирма тестовими заняттями.
    @MainActor func testMusclesAndLevel() {
        let app = open(["-TaktMusic"])
        tab(app, "Вправи")
        let chest = app.buttons["М’язи: Груди"]
        XCTAssertTrue(chest.waitForExistence(timeout: 5)); chest.tap()
        XCTAssertTrue(chest.waitForExistence(timeout: 5)); XCTAssertTrue(chest.isSelected); sleep(1); shot("19 Груди")
        reach(app, text(app, "Жим лежачи зі штангою")); shot("19а Вправи для грудей")
        tab(app, "Профіль")
        XCTAssertTrue(text(app, "Рівень 2").waitForExistence(timeout: 5)); XCTAssertTrue(text(app, "До рівня 3 ще 3 тренування").exists); shot("23 Профіль")
        reach(app, app.buttons["Калькулятор дисків"].firstMatch); app.buttons["Калькулятор дисків"].firstMatch.tap(); sleep(1); shot("24 Диски")
    }
    @MainActor func testEmpty() {
        let app = open(["-TaktEmpty"])
        XCTAssertTrue(app.buttons["Додати мої 3 дні"].waitForExistence(timeout: 15)); shot("20 Перший запуск")
        tab(app, "Історія"); shot("21 Порожня історія"); tab(app, "Музика"); shot("22 Spotify без налаштування")
    }
    @MainActor func testLightAndLargeText() {
        let app = open(["-TaktLight", "-TaktMusic"])
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 15)); shot("30 Світла тема")
        app.buttons["start"].tap(); XCTAssertTrue(app.buttons["complete"].waitForExistence(timeout: 5)); shot("31 Світле тренування")
        app.terminate()
        let big = open(["-TaktMusic", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        XCTAssertTrue(big.buttons["start"].waitForExistence(timeout: 15)); shot("32 Великий текст")
        reach(big, big.buttons["start"])
        big.buttons["start"].tap(); XCTAssertTrue(big.buttons["complete"].waitForExistence(timeout: 5)); shot("33 Тренування, великий текст")
    }
}
