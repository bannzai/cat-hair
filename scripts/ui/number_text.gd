class_name NumberText
extends RefCounted
## 画面に出す本数・金額の数字の文字列。


## 数値を 3 桁区切りで整形する (負の値は 0)
static func grouped(count: int) -> String:
	var raw_digits: String = str(maxi(0, count))
	var digit_groups: PackedStringArray = PackedStringArray()
	var cursor: int = raw_digits.length()
	while cursor > 0:
		var group_start: int = maxi(0, cursor - 3)
		digit_groups.append(raw_digits.substr(group_start, cursor - group_start))
		cursor = group_start
	digit_groups.reverse()
	return ",".join(digit_groups)
