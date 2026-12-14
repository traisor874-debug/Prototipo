extends SceneTree

const GAME_SCRIPT = preload("res://scripts/main.gd")

func _initialize() -> void:
    var game = GAME_SCRIPT.new()
    game.inventory = {1: 10}
    game.tier_values = {1: 1.0}
    game._merge_tier(1)
    assert(int(game.inventory.get(1, -1)) == 0, "Ten base coins should be consumed.")
    assert(int(game.inventory.get(2, -1)) == 1, "Ten base coins should create one tier-2 coin.")
    assert(is_equal_approx(float(game.tier_values.get(2, 0.0)), 12.0), "Tier-2 coin should pay 12x.")

    game.inventory = {1: 25}
    game.tier_values = {1: 1.0}
    game._merge_tier(1)
    assert(int(game.inventory.get(1, -1)) == 15, "A merge must preserve the 15-coin remainder.")
    assert(int(game.inventory.get(2, -1)) == 1, "A merge must add exactly one higher-tier coin.")

    game.inventory = {1: 0, 2: 10}
    game.tier_values = {1: 1.0, 2: 12.0}
    game._merge_tier(2)
    assert(int(game.inventory.get(2, -1)) == 0, "Ten tier-2 coins should be consumed.")
    assert(int(game.inventory.get(3, -1)) == 1, "Ten tier-2 coins should create one tier-3 coin.")
    assert(is_equal_approx(float(game.tier_values.get(3, 0.0)), 144.0), "Tier-3 coin should pay 144x.")

    print("PASS: merge economy")
    quit(0)
