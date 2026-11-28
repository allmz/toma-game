extends RefCounted
## Пресеты персонажей по фото-референсам (assets/refs). Стиль — мультяшный, как в Cosmic Shake.

const TOMA := {
	"name": "Тома",
	# по фото: очки, тёмные волосы в пучке, коричневый оверсайз-пуховик, широкие коричневые штаны
	"skin": Color(0.95, 0.78, 0.64),
	"hair": Color(0.13, 0.09, 0.07), "hair_style": "bun",
	"glasses": true, "glasses_color": Color(0.35, 0.3, 0.28),
	"top": "puffer", "top_color": Color(0.36, 0.24, 0.18), "sleeves": "long",
	"pants": "wide", "pants_color": Color(0.3, 0.2, 0.16),
	"shoes_color": Color(0.96, 0.96, 0.96),
	"mouth": "tongue", "necklace": true,
}

const AMINA := {
	"name": "Амина",
	# по фото: длинные светлые волосы с тёмными корнями, серьги-кольца, серое худи / чёрный образ
	"skin": Color(0.97, 0.83, 0.72),
	"hair": Color(0.55, 0.42, 0.3), "hair_tip": Color(0.85, 0.72, 0.52), "hair_style": "long",
	"hoops": true,
	"top": "hoodie", "top_color": Color(0.78, 0.79, 0.82), "sleeves": "long",
	"pants": "wide", "pants_color": Color(0.1, 0.1, 0.12),
	"shoes_color": Color(0.95, 0.95, 0.95),
	"mouth": "pout",
}

const ARUZHAN := {
	"name": "Аружан",
	# по фото: очень длинные тёмные волнистые волосы, серый корсет, тёмные джинсы;
	# тёмный тон кожи — так попросили, Аружан согласна
	"skin": Color(0.42, 0.27, 0.18),
	"hair": Color(0.1, 0.07, 0.06), "hair_tip": Color(0.16, 0.1, 0.07), "hair_style": "long_wavy",
	"top": "corset", "top_color": Color(0.33, 0.34, 0.33), "sleeves": "none",
	"pants": "wide", "pants_color": Color(0.14, 0.16, 0.24),
	"shoes_color": Color(0.95, 0.95, 0.95),
	"mouth": "tongue", "necklace": true,
}

const SYMBAT := {
	"name": "Сымбат",
	# по фото: очень длинные прямые чёрные волосы, розовый топ с пышными рукавами, белые брюки
	"skin": Color(0.96, 0.8, 0.68),
	"hair": Color(0.07, 0.05, 0.05), "hair_tip": Color(0.1, 0.07, 0.06), "hair_style": "long",
	"top": "puff_top", "top_color": Color(1.0, 0.66, 0.76), "sleeves": "puff",
	"pants": "wide", "pants_color": Color(0.97, 0.96, 0.94),
	"shoes_color": Color(0.1, 0.1, 0.1),
	"mouth": "pout",
}

const ALL := [TOMA, AMINA, ARUZHAN, SYMBAT]
