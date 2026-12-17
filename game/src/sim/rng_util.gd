class_name RngUtil
## Tohum karıştırma: ardışık tohumların (1, 2, 3...) birbirine benzer diziler üretmesini önler.

static func mix(x: int) -> int:
	x = x * 6364136223846793005 + 1442695040888963407
	x = x ^ ((x >> 29) & 0x7FFFFFFF)
	x = x * 6364136223846793005 + 1442695040888963407
	x = x ^ ((x >> 32) & 0xFFFFFFFF)
	return x


static func make(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = mix(seed_)
	for i in 4:
		r.randi()
	return r
