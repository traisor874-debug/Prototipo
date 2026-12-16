extends SceneTree
## Comprobación automática mínima de la lógica de balance (sin escena).
## Ejecutar: godot --headless --path . --script res://tests/logic_test.gd
## Sale con código 0 si todo pasa y 1 si algo falla (lo usa CI en los PR).

const MainScript := preload("res://scripts/main.gd")

var failures := 0


func _init() -> void:
    # Formato de números K/M/B/T
    _expect_eq(MainScript.format_number(0.0), "0", "formato 0")
    _expect_eq(MainScript.format_number(999.0), "999", "formato 999")
    _expect_eq(MainScript.format_number(1000.0), "1K", "formato 1K")
    _expect_eq(MainScript.format_number(1500.0), "1.5K", "formato 1.5K")
    _expect_eq(MainScript.format_number(1234567.0), "1.23M", "formato 1.23M")
    _expect_eq(MainScript.format_number(2500000000.0), "2.5B", "formato 2.5B")
    _expect_eq(MainScript.format_number(3000000000000.0), "3T", "formato 3T")
    _expect_eq(MainScript.money(1500.0), "$1.5K", "money")

    # Costos: primera moneda barata y crecimiento suave (antes $18 y x1.38)
    _expect_eq(MainScript.coin_cost_for(0), 10.0, "primera moneda $10")
    _expect_true(MainScript.coin_cost_for(1) > MainScript.coin_cost_for(0), "costo crece")
    _expect_true(MainScript.coin_cost_for(10) < 100.0, "sin muro temprano (10ª moneda < $100)")
    _expect_eq(MainScript.pad_cost_for(0), 40.0, "primer pad $40")

    # Multiplicadores reales de pad y mundo
    _expect_eq(MainScript.pad_multiplier(0), 1.0, "pad nivel 0 x1")
    _expect_eq(MainScript.pad_multiplier(4), 2.0, "pad nivel 4 x2")
    _expect_eq(MainScript.world_multiplier(0), 1.0, "mundo 1 x1")
    _expect_eq(MainScript.world_multiplier(1), 2.0, "mundo 2 x2")
    _expect_eq(MainScript.world_multiplier(2), 4.0, "mundo 3 x4")

    # Fusión: 10 -> x12, y tiers derivados del valor
    _expect_eq(MainScript.merge_result(1.0), 12.0, "fusión $1 -> $12")
    _expect_eq(MainScript.merge_result(12.0), 144.0, "fusión $12 -> $144")
    _expect_eq(MainScript.tier_for_value(1.0), 0, "tier de $1")
    _expect_eq(MainScript.tier_for_value(12.0), 1, "tier de $12")
    _expect_eq(MainScript.tier_for_value(144.0), 2, "tier de $144")

    # Combo: +4 % por golpe con tope x3
    _expect_eq(MainScript.combo_multiplier(0), 1.0, "combo 0 x1")
    _expect_true(MainScript.combo_multiplier(10) > 1.39 and MainScript.combo_multiplier(10) < 1.41, "combo 10 x1.4")
    _expect_eq(MainScript.combo_multiplier(1000), 3.0, "combo con tope x3")

    # Offline: mínimo 2 min, 50 % de la tasa, tope de 8 h
    _expect_eq(MainScript.offline_earnings(10.0, 60.0), 0.0, "offline <2 min no paga")
    _expect_eq(MainScript.offline_earnings(10.0, 3600.0), 18000.0, "offline 1 h al 50 %")
    _expect_eq(MainScript.offline_earnings(10.0, 48.0 * 3600.0), 144000.0, "offline con tope 8 h")

    if failures == 0:
        print("LOGIC TESTS: PASS")
        quit(0)
    else:
        printerr("LOGIC TESTS: FAIL (%d)" % failures)
        quit(1)


func _expect_eq(actual: Variant, expected: Variant, label: String) -> void:
    if actual != expected:
        failures += 1
        printerr("FAIL %s: esperado %s, obtenido %s" % [label, str(expected), str(actual)])


func _expect_true(condition: bool, label: String) -> void:
    if not condition:
        failures += 1
        printerr("FAIL %s" % label)
