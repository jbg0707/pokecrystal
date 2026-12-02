; Level cap: Pokemon cannot gain experience (from battles, the Day-Care, or
; Rare Candy) at or above the current cap.
; There is no cap until the player registers for the League. After that it
; rises with each Kanto badge, and again once the Champion is defeated.

DEF CHAMPION_LEVEL_CAP EQU 85

GetLevelCap::
; Return the current level cap in c (MAX_LEVEL if there is no cap).
; Preserves de and hl.
	push de
	push hl
	ld de, EVENT_BEAT_ELITE_FOUR
	ld b, CHECK_FLAG
	call EventFlagAction
	ld a, c
	and a
	ld c, CHAMPION_LEVEL_CAP
	jr nz, .done

	ld de, EVENT_REGISTERED_FOR_LEAGUE
	ld b, CHECK_FLAG
	call EventFlagAction
	ld a, c
	and a
	ld c, MAX_LEVEL
	jr z, .done

	ld hl, wKantoBadges
	ld b, (NUM_KANTO_BADGES + 7) / 8
	call CountSetBits
	ld e, a
	ld d, 0
	ld hl, BadgeLevelCaps
	add hl, de
	ld c, [hl]
.done
	pop hl
	pop de
	ret

BadgeLevelCaps:
; indexed by number of Kanto badges
	table_width 1
	db 10 ; registered, no badges
	db 20 ; 1 badge
	db 28 ; 2 badges
	db 38 ; 3 badges
	db 44 ; 4 badges
	db 50 ; 5 badges
	db 55 ; 6 badges
	db 61 ; 7 badges
	db 70 ; 8 badges
	assert_table_length NUM_KANTO_BADGES + 1

DayCareGainExp::
; Give one experience point to the Day-Care Pokemon whose box_struct is at de,
; without exceeding the level cap or MAX_DAY_CARE_EXP.
	call GetLevelCap
	ld hl, MON_LEVEL
	add hl, de
	ld a, [hl]
	cp c
	ret nc ; at or above the cap

	ld hl, MON_EXP + 2
	add hl, de
	inc [hl]
	jr nz, .clamp_to_cap
	dec hl
	inc [hl]
	jr nz, .clamp_to_cap
	dec hl
	inc [hl]
	ld a, [hl]
	cp HIGH(MAX_DAY_CARE_EXP >> 8)
	jr c, .clamp_to_cap
	ld a, HIGH(MAX_DAY_CARE_EXP >> 8)
	ld [hl], a

.clamp_to_cap
; Calculate the experience needed to reach the cap, using this Pokemon's
; growth rate without disturbing the currently loaded base data.
	push bc ; c = level cap
	ld a, [de] ; species
	dec a
	ld hl, BaseData + BASE_GROWTH_RATE
	ld bc, BASE_DATA_SIZE
	call AddNTimes
	ld a, BANK(BaseData)
	call GetFarByte
	ld b, a
	pop hl ; l = level cap
	ld a, [wBaseGrowthRate]
	push af
	ld a, b
	ld [wBaseGrowthRate], a
	push de
	ld d, l
	call CalcExpAtLevel
	pop de
	pop af
	ld [wBaseGrowthRate], a

; If exp >= exp at the cap, set it to exp at the cap.
	ld hl, MON_EXP + 2
	add hl, de
	ldh a, [hProduct + 1]
	ld b, a
	ldh a, [hProduct + 2]
	ld c, a
	ldh a, [hProduct + 3]
	ld d, a
	ld a, [hld]
	sub d
	ld a, [hld]
	sbc c
	ld a, [hl]
	sbc b
	ret c
	ld a, b
	ld [hli], a
	ld a, c
	ld [hli], a
	ld [hl], d
	ret
