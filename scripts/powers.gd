extends RefCounted
# Saxtakarın gücləri. r = nadirlik sırası (RARITY), işləmə qaydası game.gd-də _activate().

const RARITY := [["Yayğın", 40, "#6f6a62"], ["Normal", 30, "#2f7f79"], ["Nadir", 15, "#2f6fc0"], ["Əfsanəvi", 10, "#b86a00"], ["Ultimate", 5, "#b3247a"]]
const ALL := {
	extra = {r = 0, n = "Əlavə göz", d = "+1 baxış haqqı."},
	long = {r = 0, n = "Uzun boyun", d = "Növbəti baxış 2 saniyə uzun olur."},
	first = {r = 0, n = "Hərf ovu", d = "Sözlərin ilk hərflərini göstərir."},
	last = {r = 0, n = "Son hərf", d = "Sözlərin son hərflərini göstərir."},
	vowels = {r = 0, n = "Saitlər", d = "Tapşırığın yalnız saitlərini göstərir."},
	count = {r = 0, n = "Say-hesab", d = "Neçə söz və neçə hərf olduğunu deyir."},
	more_time = {r = 0, n = "Əlavə vaxt", d = "Çəkmə vaxtına 20 saniyə artırır."},
	less_time = {r = 0, n = "Tələsdirən", d = "Çəkmə vaxtından 20 saniyə azaldır."},
	smoke = {r = 1, n = "Tüstü", d = "6 saniyə başqaları başını qaldıra bilmir."},
	lengths = {r = 1, n = "Söz sayğacı", d = "Hər sözün uzunluğunu və ilk hərfini göstərir."},
	decoy = {r = 1, n = "Yalançı kölgə", d = "Başqa oyunçu 3 saniyə boylanır kimi görünür."},
	slip = {r = 1, n = "Sürüşkən boyun", d = "Növbəti baxışdan sonra səni tutmağa 1 saniyə qalır."},
	colors = {r = 1, n = "Rəng qarışığı", d = "10 saniyə başqalarının rəngi özbaşına dəyişir."},
	thick = {r = 1, n = "Yoğun qələm", d = "10 saniyə başqaları yalnız qalın qələmlə çəkir."},
	neck = {r = 1, n = "Boyun tutulması", d = "15 saniyə başqaları başını cəmi 1 saniyə qaldıra bilir."},
	ghost = {r = 2, n = "Görünməz boyun", d = "Növbəti baxışını heç kim görmür və tuta bilmir."},
	word = {r = 2, n = "Bir söz", d = "Tapşırığın bir sözünü açır."},
	photo = {r = 2, n = "Fotoyaddaş", d = "Növbəti baxdığın şəkil 15 saniyə küncdə qalır."},
	dark = {r = 2, n = "İşıq söndü", d = "6 saniyə başqalarının ekranı qaralır."},
	refill = {r = 2, n = "Dolu göz", d = "+3 baxış haqqı."},
	six = {r = 2, n = "Altı qapı", d = "6 variant göstərir, biri düzdür."},
	shield = {r = 3, n = "Qalxan", d = "Səni düzgün tutan ilk ittiham boşa çıxır."},
	bird = {r = 3, n = "Quş baxışı", d = "3 saniyə bütün açıq kağızları göstərir."},
	three = {r = 3, n = "Üç qapı", d = "3 variant göstərir, biri düzdür."},
	lock = {r = 3, n = "Kilid", d = "12 saniyə heç kim ittiham edə bilmir."},
	chaos = {r = 3, n = "Kütləvi çaşqınlıq", d = "İşlət, sonra kiminsə kağızına boylan: həmin an hamı bir-birinə boylanır kimi görünür."},
	mind = {r = 4, n = "Beyin oxuma", d = "Tapşırığı tam göstərir."},
	freeze = {r = 4, n = "Vaxt oğrusu", d = "8 saniyə səndən başqa hamının qələmi donur."},
	endless = {r = 4, n = "Sonsuz göz", d = "Tur bitənə qədər baxış haqqın tükənmir."},
	thief = {r = 4, n = "Səs oğrusu", d = "Səsvermədə sənə verilən 2 səs sayılmır."},
}
# Başqa oyunçuların ekranına təsir edənlər: müddət (ms) və onlara çıxan bildiriş.
const EFFECTS := {
	smoke = [6000, "Tüstü! Başını qaldıra bilmirsən."],
	colors = [10000, "Rənglər qarışdı!"],
	thick = [10000, "Qələmin yoğunlaşdı!"],
	neck = [15000, "Boynun tutuldu! Başını çox saxlaya bilmirsən."],
	dark = [6000, "İşıq söndü!"],
	lock = [12000, "Kilid! 12 saniyə ittiham etmək olmur."],
	freeze = [8000, "Qələmin dondu!"],
}


static func roll() -> String:
	var n := randi() % 100
	var r := 0
	while n >= RARITY[r][1]:
		n -= RARITY[r][1]
		r += 1
	return ALL.keys().filter(func(k): return ALL[k].r == r).pick_random()


# Tapşırıq haqqında ipucu. Güc ipucu vermirsə boş mətn.
static func clue(id: String, prompt: String) -> String:
	var words := prompt.split(" ", false)
	match id:
		"first":
			return "İlk hərflər: " + " ".join(Array(words).map(func(w): return w[0].to_upper() + "…"))
		"last":
			return "Son hərflər: " + " ".join(Array(words).map(func(w): return "…" + w[-1]))
		"vowels":
			var out := ""
			for c in prompt:
				out += c if c == " " or c in "aeəıioöuüAEƏIİOÖUÜ" else "_"
			return "Saitlər: " + out
		"count":
			return "%d söz, %d hərf" % [words.size(), "".join(words).length()]
		"lengths":
			return "Sözlər: " + "  ".join(Array(words).map(func(w): return w[0].to_upper() + "_".repeat(w.length() - 1) + "(%d)" % w.length()))
		"word":
			var big := Array(words).filter(func(w): return w.length() > 3)
			return "Sözlərdən biri: " + (big if big else Array(words)).pick_random()
		"mind":
			return "Tapşırıq: " + prompt
	return ""
