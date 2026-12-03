; Test loadout (debug ROM only).
;
; When TEST_LOADOUT is TRUE, choosing NEW GAME in pokecrystal_debug.gbc skips
; the intro and drops you at TEST_SPAWN with the party, bag and flags below.
; Edit this file for whatever change is being tested, then `make crystal_debug`.
; Set TEST_LOADOUT to FALSE to get the normal New Game in the debug ROM.
; The normal ROM (pokecrystal.gbc) never includes any of this.

DEF TEST_LOADOUT  EQU TRUE
DEF TEST_SPAWN    EQU SPAWN_LAKE_OF_RAGE ; see data/maps/spawn_points.asm
DEF TEST_LANDMARK EQU LANDMARK_LAKE_OF_RAGE
DEF TEST_MONEY    EQU 100000
DEF TEST_WILD_ITEM EQU NO_ITEM ; every wild Pokemon holds this (NO_ITEM = normal)

MACRO test_mon
; species, level, held item, move 1, move 2, move 3, move 4
; If move 1 is NO_MOVE, the Pokemon keeps its normal level-up moves.
	db \1, \2, \3, \4, \5, \6, \7
ENDM

MACRO test_item
; item, quantity
	db \1, \2
ENDM

; Current test: Null Field.
; Every wild Pokemon holds Null Field (TEST_WILD_ITEM), so your items should
; do nothing in wild battles:
; - Snorlax's Leftovers should never restore HP after it's hit.
; - Charizard's Sun Shard should NOT give +1 Speed after Sunny Day.
; Set TEST_WILD_ITEM to NO_ITEM and rebuild to see both work normally.
TestParty:
	test_mon SNORLAX,   30, LEFTOVERS, SPLASH, HARDEN, TACKLE, NO_MOVE
	test_mon CHARIZARD, 30, SUN_SHARD, SUNNY_DAY, SPLASH, FLAMETHROWER, NO_MOVE
	db -1

TestBagItems:
	test_item NULL_FIELD,   1
	test_item LEFTOVERS,    1
	test_item EVIOLITE,     1
	test_item CURSED_STONE, 1
	test_item TINTED_LENS,  1
	test_item GUTS_TOKEN,   1
	test_item SUN_SHARD,    1
	test_item OLD_FLAME,    1
	test_item BOND_CHARM,   1
	test_item SOUL_GEM,     1
	test_item RARE_CANDY,  99
	test_item MAX_POTION,  99
	test_item FULL_HEAL,   99
	test_item MAX_REPEL,   99
	test_item ULTRA_BALL,  99
	db -1

TestLoadout_Extra:
; Any other setup for the current test goes here, e.g.:
;	ld a, %00000111 ; first three Kanto badges
;	ld [wKantoBadges], a
;	ld de, EVENT_REGISTERED_FOR_LEAGUE
;	ld b, SET_FLAG
;	call EventFlagAction
	ret

; ------------------------------------------------------------------
; Machinery below; shouldn't need editing.

TestLoadout_WildItem:
; Returns c = the item every wild Pokemon should hold (NO_ITEM = normal rules).
	ld c, TEST_WILD_ITEM
	ret

TestLoadout_Enabled:
; Returns c = TRUE if the test loadout should replace the intro.
	ld c, TEST_LOADOUT
	ret

TestLoadout:
	ld hl, .PlayerName
	ld de, wPlayerName
	ld bc, NAME_LENGTH
	call CopyBytes
	ld hl, .RivalName
	ld de, wRivalName
	ld bc, NAME_LENGTH
	call CopyBytes

	ld a, (TEST_MONEY >> 16) & $ff
	ld [wMoney], a
	ld a, (TEST_MONEY >> 8) & $ff
	ld [wMoney + 1], a
	ld a, TEST_MONEY & $ff
	ld [wMoney + 2], a

	call .GiveParty
	call .GiveItems
	call TestLoadout_Extra

	ld a, TEST_LANDMARK
	ld [wPrevLandmark], a
	ld a, TEST_SPAWN
	ld [wDefaultSpawnpoint], a
	ret

.GiveParty:
	ld hl, TestParty
.mon_loop
	ld a, [hli]
	cp -1
	ret z
	ld [wCurPartySpecies], a
	ld a, [hli]
	ld [wCurPartyLevel], a
	push hl
	xor a ; PARTYMON
	ld [wMonType], a
	farcall TryAddMonToParty

; de = the new mon's struct
	ld a, [wPartyCount]
	dec a
	ld hl, wPartyMon1
	ld bc, PARTYMON_STRUCT_LENGTH
	call AddNTimes
	ld d, h
	ld e, l
	pop hl ; held item

	ld a, [hli]
	push hl
	ld hl, MON_ITEM
	add hl, de
	ld [hl], a
	pop hl ; move 1

; moves: keep the defaults if move 1 is NO_MOVE
	ld a, [hl]
	and a
	jr z, .keep_moves
	push hl
	ld hl, MON_MOVES
	add hl, de
	ld d, h
	ld e, l
	pop hl
	ld b, NUM_MOVES
.move_loop
	ld a, [hli]
	ld [de], a
	push hl
	push de
	push bc
	ld hl, MON_PP - MON_MOVES
	add hl, de
	push hl
	call .GetPP
	pop hl
	ld [hl], a
	pop bc
	pop de
	pop hl
	inc de
	dec b
	jr nz, .move_loop
	jr .mon_loop

.keep_moves
	ld bc, NUM_MOVES
	add hl, bc
	jr .mon_loop

.GetPP:
; a = move -> a = its base PP (0 for NO_MOVE)
	and a
	ret z
	dec a
	ld hl, Moves + MOVE_PP
	ld bc, MOVE_LENGTH
	call AddNTimes
	ld a, BANK(Moves)
	jp GetFarByte

.GiveItems:
	ld hl, TestBagItems
.item_loop
	ld a, [hli]
	cp -1
	ret z
	ld [wCurItem], a
	ld a, [hli]
	ld [wItemQuantityChange], a
	push hl
	ld hl, wNumItems
	call ReceiveItem
	pop hl
	jr .item_loop

.PlayerName:
	dname "RED", NAME_LENGTH
.RivalName:
	dname "BLUE", NAME_LENGTH
