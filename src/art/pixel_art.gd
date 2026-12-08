extends RefCounted
## HD pixel art defined as data: ASCII grids + one shared palette (consistent density, colors, light from top-left).
## Textures are built at runtime with an automatic dark outline, then cached. No external art files needed,
## and every sprite stays crisp at any integer scale (nearest filtering).

const OUTLINE := Color("1a1424")
## Characters drawn at 2 texels per logical pixel (tools/gen_sprites.py). They report a logical
## size_of() of half their texel size, so every screen keeps the same on-screen footprint.
const HD = preload("res://src/art/sprites_hd.gd")

const PAL := {
	"w": "f4f1e8", "g": "b8b5c4", "G": "7d7a8c", "d": "4a4658", "D": "2e2a3a",
	"s": "f2c29b", "S": "c98d6b", "h": "2e2638", "H": "5a4a6e",
	"b": "3f6fd8", "B": "2a4596", "c": "5ee3ff", "C": "2a9fc0", "l": "a8d8ff",
	"r": "e8434f", "R": "a52a3a", "y": "ffd166", "Y": "e89b2e", "o": "ff8a3d",
	"p": "9b5de5", "P": "5b3a8c", "m": "ff5ef2", "n": "5bd16b", "N": "2f8a4a",
	"u": "a9734a", "U": "6b4428", "e": "141018", "v": "fff6d6", "V": "e6d6a8",
	"k": "1a1424", "t": "d9a066", "T": "8f5f3a", "z": "c8b8a0", "Z": "8a7a66",
	"q": "ffb3c7", "x": "ffffff",
}

const SPRITES := {
	"player": [
		".......hhhhhhh.......",
		".....hhhhhhhhhhh.....",
		"....hhhhhhhhhhhhh....",
		"....hhsssssssssHh....",
		"....hssssssssssssh...",
		"....sssssssssssssS...",
		"....ssGGGsssGGGssS...",
		"....sssssssssssssS...",
		"....ssssssSSsssssS...",
		".....sssssssssssS....",
		"......SssssssssS.....",
		"........sssss........",
		".....wwwwwbbwwww.....",
		"...wwwwwwwbbwwwwww...",
		"..gwwwwwwwbbwwwwwwg..",
		"..gwwwwwwwbbwwwwwwg..",
		"..gwwwwwwwbbwvvvvwg..",
		"..gwwwwwwwBBwvrrvwg..",
		"..sswwwwwwbbwvvvvss..",
		"..ss.wwwwwbbwwwww.ss.",
		"..ss.wwwwwwwwwwww.ss.",
		".....ddddddddddddd...",
		".....ddddddddddddd...",
		".....dddddd.dddddd...",
		".....ddddd...ddddd...",
		".....ddddd...ddddd...",
		".....ddddd...ddddd...",
		"....eeeeee...eeeeee..",
		"....eeeeee...eeeeee..",
	],
	"xiaoyin": [
		"....vvvvvvvv....",
		"....vVVVVVVv....",
		"..gggggggggggg..",
		".gwwwwwwwwwwwwg.",
		".gwwwwwwwwwwwwg.",
		".gwweewwwweewwg.",
		".gwweewwwweewwg.",
		".gwwwwwqqwwwwwg.",
		".gwwwwwwwwwwwwg.",
		".GGGGGGGGGGGGGG.",
		".GdddddddddddcG.",
		".GGGGGGGGGGGGGG.",
		"..vvvvvvvvvvvv..",
		"..vVVVVVVVVVVv..",
		"...G........G...",
	],
	"meow": [
		"..h.........h...",
		"..hh.......hh...",
		"..hqh.....hqh...",
		"..hhhhhhhhhhh...",
		".hhhhhhhhhhhhh..",
		".hhyyhhhhhyyhh..",
		".hhyehhhhhyehh..",
		".hhhhhhqhhhhhh..",
		".hhhhheeehhhhh..",
		"..hhhhhhhhhhh...",
		"...wwwwrwwww....",
		"..DDDwwrwwDDD...",
		".DDDDDwrwDDDDD..",
		".DDDDDDRDDDDDD..",
		".hhDDDDDDDDDhh..",
		"...DDDDDDDDD..hh",
		"...DDD...DDD...h",
		"...hhh...hhh....",
	],
	"wang": [
		"......ssssssss......",
		".....ssssssssss.....",
		"....hssssssssssh....",
		"....hssssssssssh....",
		"....seeeesseeeeS....",
		"....seccesseccS.....",
		"....seeeesseeeeS....",
		"....sssssSSsssss....",
		"....sssshhhhssss....",
		".....sssRRRRsss.....",
		"......SssssssS......",
		"....bbbwwrrwwbbb....",
		"..bbbbbwwrrwwbbbbb..",
		"..bbbbbbwrrwbbbbbb..",
		"..bbbbbbbrrbbbbbbb..",
		"..bbbbbbbRRbbbbbbb..",
		"..ssbbbbbbbbbbbbss..",
		"..ss.bbbbbbbbbb.ss..",
		".....DDDDDDDDDD.....",
		".....DDDD..DDDD.....",
		".....DDDD..DDDD.....",
		"....eeeee..eeeee....",
	],
	"printer": [
		"......vvvvvvvvvv......",
		"......vVVVVVVVVv......",
		"......vvvvvvvvvv......",
		"..gggggggggggggggggg..",
		".gwwwwwwwwwwwwwwwwwwg.",
		".gwwrrwwwwwwwwwwrrwwg.",
		".gwwwrrwwwwwwwwrrwwwg.",
		".gwweeeewwwwwweeeewwg.",
		".gwweeyewwwwwweyeewwg.",
		".gwwwwwwwwwwwwwwwwwwg.",
		".GGGGGGGGGGGGGGGGGGGG.",
		".GeeeeeeeeeeeeeeeeeeG.",
		".GevvvvvvvvvvvvvvvveG.",
		".GGGGGvvvvvvvvvvGGGGG.",
		".GddddvVVVVVVVVvddddG.",
		".GdcdddvvvvvvvvddddrG.",
		".GGGGGGGvvvvvvGGGGGGG.",
		"..GG.....vvvv.....GG..",
		"..........vv..........",
	],
	"late_notice": [
		"y...................y",
		"yy.................yy",
		"yyy...vvvvvvvvv...yyy",
		".yyyvvvvvvvvvvvvvyyy.",
		"..yvvVvvvvvvvvvVvvy..",
		"...vvvVvvvvvvvVvvv...",
		"...vvvvVvvvvvVvvvv...",
		"...vvvvvVvrvVvvvvv...",
		"...vveevvVrVvveevv...",
		"...vveevvvVvvveevv...",
		"...vvvvvvvvvvvvvvv...",
		"...vvvvvrrrrrvvvvv...",
		"...vvvvvvvvvvvvvvv...",
		"...vvvrrrrrrrrrvvv...",
		"...vvvrwwwwwwwrvvv...",
		"...vvvrrrrrrrrrvvv...",
		"...vvvvvvvvvvvvvvv...",
	],
	"monday_clone": [
		".r..r..r..r.",
		"rrrrrrrrrrrr",
		"rwwwwwwwwwwr",
		"rRRRRRRRRRRr",
		"wwwwwwwwwwww",
		"wwRRwRwRwRRw",
		"wwRwRRwRwRwR",
		"wwwwwwwwwwww",
		"wweewwwweeww",
		"wwwwwwwwwwww",
		"wwwweeeewwww",
		"wwwewwwwewww",
		"gwwwwwwwwwwg",
		".gggggggggg.",
		"..dd....dd..",
	],
	"intern": [
		"....hhhhhhhh....",
		"...hhhhhhhhhh...",
		"...hsssssssssh..",
		"..hsssssssssss..",
		"..sseessssseess.",
		"..sseessssseess.",
		"..qqsssssssssqq.",
		"..sssssqqqsssss.",
		"...sssssssssss..",
		"....SsssssssS...",
		"...yywwwwwwwyy..",
		"..yyywwwwwwwyyy.",
		"..sswwvvvvvwwss.",
		"..sswwvbbbvwwss.",
		"....wwvvvvvww...",
		"....bbbbbbbbb...",
		"....bbb...bbb...",
		"...eeee...eeee..",
	],
	"yesterday": [
		".....zzzzzzzz.....",
		"....zzzzzzzzzz....",
		"...zzZZZZZZZZzz...",
		"...zZvvvvvvvvZz...",
		"...zZvvvvvvvvZz...",
		"...zZvZZvvZZvZz...",
		"...zZvvvvvvvvZz...",
		"...zZvvvZZvvvZz...",
		"....ZvvvvvvvvZ....",
		"....zzZvvvvZzz....",
		"..zzzzzzzzzzzzzz..",
		".zzZzzzzzzzzzzZzz.",
		".zZZzzzzzzzzzzZZz.",
		".zZ.zzzzzzzzzz.Zz.",
		"....zzzzzzzzzz....",
		"....zzZzzzzZzz....",
		".....zz.zz.zz.....",
		"......z..z..z.....",
	],
	"shredder": [
		"....vvvv..vvvv....",
		"....vVVv..vVVv....",
		"..GGGGGGGGGGGGGG..",
		".GddddddddddddddG.",
		".GddrrddddddrrddG.",
		".GdddrrddddrrdddG.",
		".GddeeeeddeeeeddG.",
		".GddeyeeddeeyeddG.",
		".GddddddddddddddG.",
		".GewewewewewewewG.",
		".GwewewewewewewdG.",
		".GGGGGGGGGGGGGGGG.",
		".GggggggggggggggG.",
		".GgggggrrrrgggggG.",
		".GggggggggggggggG.",
		".GGGGGGGGGGGGGGGG.",
		"..ee..........ee..",
	],
	"courier": [
		"......gggggg......",
		"....ggwwwwwwgg....",
		"...gwwwwrwwwwwg...",
		"...gwwwwrwwwwwg...",
		"...gwwwwrrrrwwg...",
		"...gwwwwwwwwwwg...",
		"....ggwwwwwwgg....",
		".....ccccccccc....",
		".....ceeccceec....",
		".....ccccccccc....",
		"...ppppppppppppp..",
		"..pppppppppppuuuu.",
		"..ppPppppppppuUUu.",
		"..ss.pppppppputtu.",
		"..ss.pppppppppuuu.",
		".....PPPPPPPPP....",
		".....PPPP.PPPP....",
		"....eeeee.eeeee...",
	],
	"eternal_monday": [
		"...yy....r..r..r..r..r..r....yy....",
		"..yYYy.rrrrrrrrrrrrrrrrrrrrr.yYYy..",
		"..yYYyrrwwwwwwwwwwwwwwwwwwwwryYYy..",
		"...yy.rRRRRRRRRRRRRRRRRRRRRRr.yy...",
		"......wwwwwwwwwwwwwwwwwwwwwww......",
		"......wwwRRRwwwRRRwwwRRwwRRww......",
		"......wwwRwRwRwRwRwwRwwRwwRww......",
		"......wwwRwRwRwRRRwwRwwRRwRww......",
		"......wwwwwwwwwwwwwwwwwwwwwww......",
		"......wwrrrrwwwwwwwwwwwrrrrww......",
		"......wwwwrrrwwwwwwwwrrrwwwww......",
		"......wwweeeewwwwwwwweeeewwww......",
		"......wwweeyewwwwwwwweyeewwww......",
		"......wwweeeewwwwwwwweeeewwww......",
		"......wwwwwwwwwwwwwwwwwwwwwww......",
		"......wwwwwwwwwwwwwwwwwwwwwww......",
		"......wwwwweeeeeeeeeeeeewwwww......",
		"......wwwweRwRwRwRwRwRweewwww......",
		"......wwwweeeeeeeeeeeeeewwwww......",
		"......wwwwwwwwwwwwwwwwwwwwwww......",
		"......gwwwwwwwwwwwwwwwwwwwwwg......",
		".......gggggggggggggggggggggg......",
		".........DD.............DD.........",
		"........DDD.............DDD........",
	],
	"vending": [
		"..rrrrrrrrrrrr..",
		".rRRRRRRRRRRRRr.",
		".rccccccccccccr.",
		".rcrrcccccrrccr.",
		".rceecccccceecr.",
		".rccccccccccccr.",
		".rRRRRRRRRRRRRr.",
		".rbybnbybnbyRgr.",
		".rbybnbybnbyRgr.",
		".rRRRRRRRRRRRdr.",
		".royoyoyoyoyRgr.",
		".royoyoyoyoyRgr.",
		".rRRRRRRRRRRRRr.",
		".reeeeeeeeeeeer.",
		".rRRRRRRRRRRRRr.",
		"..dd........dd..",
	],
	"dog": [
		"..YY......YY....",
		".YoY......YoY...",
		".YooYYYYYYooY...",
		".YoooooooooooY..",
		".YoewoooooewoY..",
		".YoeeoooooeeoY..",
		".YwwwwwewwwwwY..",
		"..wwwwweeewww...",
		"...wwwwwwwww....",
		"....rrrrrrr.....",
		"...oooorooooo...",
		"..ooooooooooooo.",
		"..ooowwwwwwoooo.",
		"..oo.oooooo.ooo.",
		"..ww.ww..ww.ww..",
	],
	"copier": [
		"..vvvvvvvvvvvvvvvv..",
		".gggggggggggggggggg.",
		".gwwwwwwwwwwwwwwwwg.",
		".gwwwweewwwweewwwwg.",
		".gwwwweewwwweewwwwg.",
		".gwwwwwwwccwwwwwwwg.",
		".gwwwwwwwwwwwwwwwwg.",
		".GGGGGGGGGGGGGGGGGG.",
		".GddddddddddddddddG.",
		".GdvvvvvvvvvvvvvvdG.",
		".GddddddddddddddddG.",
		".GdvvvvvvvvvvvvvvdG.",
		".GGGGGGGGGGGGGGGGGG.",
		"..ee............ee..",
	],
	"letter": [
		"vvvvvvvvvvvvvvvvvv",
		"vVvvvvvvvvvvvvvvVv",
		"vvVvvvvvvvvvvvvVvv",
		"vvvVvvvvvvvvvvVvvv",
		"vvvvVvvvvvvvvVvvvv",
		"vvvvvVvvrrvvVvvvvv",
		"vvvvvvVrrrrVvvvvvv",
		"vvvvvvvrrrrvvvvvvv",
		"vvvvvvvvrrvvvvvvvv",
		"vvvvvvvvvvvvvvvvvv",
		"vvvbbbbbbbbbbvvvvv",
		"vvvvvvvvvvvvvvvvvv",
		"vvvbbbbbbbvvvvvvvv",
		"vvvvvvvvvvvvvvvvvv",
	],
	"system": [
		"..cccccccc..",
		".cCCCCCCCCc.",
		"cCcccccccccC",
		"cCccwwwwccCc",
		"cCcwcccwccCc",
		"cCccccwcccCc",
		"cCcccwccccCc",
		"cCcccccccccC",
		"cCcccwccccCc",
		".cCCCCCCCCc.",
		"..cccccccc..",
	],
}

## Small 12x12 icons: card art, map nodes, intents, statuses (8x8 also fine).
const ICONS := {
	"coffee": ["............", "...c..c.....", "....c..c....", "............", ".wwwwwwww...", ".wUUUUUUwww.", ".wUUUUUUw.w.", ".wUUUUUUwww.", ".wUUUUUUw...", "..wwwwww....", ".gggggggg...", "............"],
	"palm": ["....s.s.....", "...ss.ss....", "...ss.ss.s..", ".s.ss.ss.s..", ".s.ssssssss.", ".sssssssss..", "..ssssssss..", "..sssssssS..", "...sssssS...", "...SsssS....", "....SSS.....", "............"],
	"error": ["............", ".rrrrrrrrrr.", ".rwwwwwwwwr.", ".rwrwwwwrwr.", ".rwwrwwrwwr.", ".rwwwrrwwwr.", ".rwwwrrwwwr.", ".rwwrwwrwwr.", ".rwrwwwwrwr.", ".rwwwwwwwwr.", ".rrrrrrrrrr.", "............"],
	"phone": ["............", "..rrrrrrrr..", ".rrRRRRRRrr.", ".rr......rr.", "............", "...rrrrrr...", "..rrwwwwrr..", "..rrwrrwrr..", "..rrwwwwrr..", "..rrrrrrrr..", "..RRRRRRRR..", "............"],
	"warning": [".....rr.....", "....rrrr....", "....rrrr....", "...rryyrr...", "...rryyrr...", "..rrryyrrr..", "..rrryyrrr..", ".rrrrrrrrrr.", ".rrrryyrrrr.", "rrrrrrrrrrrr", "RRRRRRRRRRRR", "............"],
	"stamp": ["....uuuu....", "...uttttu...", "...uttttu...", "....uttu....", "....uttu....", "....uttu....", "..UUUUUUUU..", ".UttttttttU.", ".UUUUUUUUUU.", ".rrrrrrrrrr.", ".RRRRRRRRRR.", "............"],
	"folder": ["............", ".yyyy.......", ".yYYYyyyyyy.", ".yyyyyyyyyy.", ".yYYYYYYYYy.", ".yYvvvvvvYy.", ".yYvrrrrvYy.", ".yYvvvvvvYy.", ".yYYYYYYYYy.", ".yyyyyyyyyy.", "............", "............"],
	"fire": [".....r......", "....rr......", "....rro.....", "...rroo..r..", "..rrooo.rr..", "..rroyoorr..", ".rrooyyoorr.", ".rroyyyyorr.", ".rroyyyyorr.", "..rroyyorr..", "...rrrrrr...", "............"],
	"stapler": ["............", "............", "..ddddddddd.", ".dGGGGGGGGd.", ".dddddddddd.", "...g........", "..dddddddd..", ".dGGGGGGGGd.", ".dddddddddd.", "............", "..g.g.g.g...", "............"],
	"chart": ["............", ".w..........", ".w.......rr.", ".w......rrr.", ".w..r..rr...", ".w.rrrrr....", ".wrr.rr.....", ".w..........", ".w.bb.yy.nn.", ".w.bb.yy.nn.", ".wwwwwwwwww.", "............"],
	"transfer": ["............", "...b........", "..bb........", ".bbbbbbbbb..", "..bb........", "...b........", "........b...", "........bb..", "..bbbbbbbbb.", "........bb..", "........b...", "............"],
	"contract": ["............", "..vvvvvvv...", "..vVVVVVvv..", "..vvvvvvvvv.", "..vVVVVVVVv.", "..vvvvvvvvv.", "..vVVVVVVVv.", "..vvvvvvvvv.", "..vVVVVvbbv.", "..vvvvvvbvv.", "..vvvvvvvvv.", "............"],
	"scroll": ["............", ".uvvvvvvvu..", ".uvVVVVVVvu.", "..vvvvvvvv..", "..vVVVVVVv..", "..vvvvvvvv..", "..vVVVVVVv..", "..vvvvvvvv..", "..vVVVVVVv..", ".uvvvvvvvvu.", ".uuuuuuuuu..", "............"],
	"cat": ["............", ".h......h...", ".hh....hh...", ".hhhhhhhh...", "hhyhhhhyhh..", "hhehhhhehh..", "hhhhqqhhhh..", ".hhhhhhhh...", "..wwwrwww...", ".DDDDrDDDD..", ".DDDDDDDDD..", "............"],
	"gavel": ["............", "..uuuuu.....", ".uUUUUUu....", ".uuuuuuu....", "....uu......", "....uu......", ".....uu.....", "......uu....", ".......uu...", "............", ".UUUUUUUUU..", "............"],
	"clock": ["............", "...wwwwww...", "..wwwwwwww..", ".wwwwrwwwww.", ".wwwwrwwwww.", ".wwwwrwwwww.", ".wwwwrrrrww.", ".wwwwwwwwww.", "..wwwwwwww..", "...wwwwww...", "..d......d..", "............"],
	"lock": ["............", "....gggg....", "...g....g...", "...g....g...", "..yyyyyyyy..", "..yYYYYYYy..", "..yYYeeYYy..", "..yYYeeYYy..", "..yYYYYYYy..", "..yyyyyyyy..", "............", "............"],
	"power": ["............", ".....n......", "..n..n..n...", ".n...n...n..", ".n...n...n..", ".n.......n..", ".n.......n..", "..n.....n...", "...nnnnn....", "............", "............", "............"],
	"e404": ["............", ".m..m.mm.m..", ".m..mm..mm..", ".mmmmm..mmm.", "....mm..m.m.", "....m.mm..m.", "............", ".cccccccccc.", ".c.c.c.c.c..", "..c.c.c.c.c.", ".cccccccccc.", "............"],
	"drip": ["......c.....", ".....cc.....", ".....cc.....", "....cccc....", "....clcc....", "...cclccc...", "...ccccCc...", "...cccCCc...", "....cCCc....", ".....cc.....", "............", "..c.....c..."],
	"bsod": ["............", "bbbbbbbbbbbb", "bwbbbbbbbbbb", "bbwbbbbbbbbb", "bwbbbwwwwbbb", "bbbbbbbbbbbb", "bwwwwwwwbbbb", "bbbbbbbbbbbb", "bwwwwbbbbbbb", "bbbbbbbbbbbb", "BBBBBBBBBBBB", "............"],
	"coin": ["............", "...yyyyyy...", "..yYYYYYYy..", ".yYyyyyyyYy.", ".yYyYYYyyYy.", ".yYyYyyyyYy.", ".yYyYYYyyYy.", ".yYyyyYyyYy.", ".yYyYYYyyYy.", "..yYYYYYYy..", "...yyyyyy...", "............"],
	"vending": [".rrrrrrrrrr.", ".rccccccccr.", ".rccccccccr.", ".rRRRRRRRRr.", ".rbynbynRgr.", ".rbynbynRgr.", ".rRRRRRRRdr.", ".royoyoyRgr.", ".rRRRRRRRRr.", ".reeeeeeeer.", ".rrrrrrrrrr.", "..d......d.."],
	"copier": ["............", ".vvvvvvvvvv.", ".gggggggggg.", ".gwwwwwwwwg.", ".gwwwwwccwg.", ".GGGGGGGGGG.", ".GdvvvvvvdG.", ".GddddddddG.", ".GdvvvvvvdG.", ".GGGGGGGGGG.", ".ee......ee.", "............"],
	"chair": ["............", "...bbbbbb...", "...bBBBBb...", "...bBBBBb...", "...bBBBBb...", "...bbbbbb...", "..bbbbbbbb..", "..BBBBBBBB..", ".....dd.....", ".....dd.....", "...dddddd...", "..e..e...e.."],
	"projector": ["............", "............", "..gggggggg..", ".gwwwwwwwwg.", ".gwwwyyywwg.", ".gwwyyyyywg.", ".gwwwyyywwg.", ".gggggggggg.", "...d....d...", "..ddd..ddd..", "............", "............"],
	"robot": [".....r......", ".....g......", "..gggggggg..", "..gccggccg..", "..gccggccg..", "..gggggggg..", "..ggrrrrgg..", "..gggggggg..", ".dddddddddd.", ".d.dddddd.d.", "...dd..dd...", "............"],
	"macro": ["............", ".nnnnnnnnnn.", ".n........n.", ".n.n......n.", ".n..n.....n.", ".n.n..nnn.n.", ".n........n.", ".n........n.", ".nnnnnnnnnn.", "............", "............", "............"],
	"mail": ["............", "............", ".vvvvvvvvvv.", ".vVvvvvvvVv.", ".vvVvvvvVvv.", ".vvvVvvVvvv.", ".vvvvVVvvvv.", ".vvvvvvvvvv.", ".vvvvvvvvvv.", "............", "....rrrr....", "............"],
	"shred": ["............", "..v.v.v.v...", "..v.v.v.v...", "..vv..v.vv..", "...v.vv..v..", "..v..v.v.v..", "...v.v..v...", "..v...v.v...", "............", "............", "............", "............"],
	"hourglass": ["............", "..uuuuuuuu..", "...vyyyyv...", "....vyyv....", ".....yy.....", ".....vv.....", "....vyyv....", "...vyyyyv...", "..uuuuuuuu..", "............", "............", "............"],
	"timeclock": ["............", "..gggggggg..", ".gwwwwwwwwg.", ".gwwwrwwwwg.", ".gwwwrrrwwg.", ".gwwwwwwwwg.", ".gggggggggg.", ".gdeeeeeedg.", ".gdddddddd..", ".gggggggggg.", "............", "............"],
	# map nodes
	"n_battle": ["............", ".r........r.", "..r......r..", "...r....r...", "....r..r....", ".....rr.....", ".....rr.....", "....r..r....", "...r....r...", "..ee....ee..", ".ee......ee.", "............"],
	"n_elite": ["............", "..y..y..y...", "..yy.yy.yy..", "..yyyyyyyy..", "..yryyyyry..", "..yyyyyyyy..", "..YYYYYYYY..", "...rr..rr...", "..r..rr..r..", "..r..rr..r..", "............", "............"],
	"n_boss": ["............", "..r.r.r.r...", ".rrrrrrrrr..", ".rwwwwwwwr..", ".wwwwwwwww..", ".weewwweew..", ".wwwwwwwww..", ".wweeeeeww..", ".wwwwwwwww..", "..ggggggg...", "............", "............"],
	"n_shop": ["............", "...yyyyyy...", "..yYYYYYYy..", ".yYyyyyyyYy.", ".yYyYYYyyYy.", ".yYyYyyyyYy.", ".yYyYYYyyYy.", ".yYyyyYyyYy.", ".yYyYYYyyYy.", "..yYYYYYYy..", "...yyyyyy...", "............"],
	"n_event": ["............", "...pppppp...", "..pp....pp..", "..pp....pp..", "......ppp...", ".....pp.....", ".....pp.....", "............", ".....pp.....", ".....pp.....", "............", "............"],
	"n_rest": ["............", "....c.c.....", ".....c.c....", "............", ".wwwwwwwww..", ".wnnnnnnnwww", ".wnnnnnnnw.w", ".wnnnnnnnwww", "..wwwwwww...", ".ggggggggg..", "............", "............"],
	"n_special": ["............", "..m......m..", "...m....m...", "....mmmm....", "...mmmmmm...", "..mmyyyymm..", "..mmyyyymm..", "...mmmmmm...", "....mmmm....", "...m....m...", "..m......m..", "............"],
	# intents
	"i_attack": [".........ww.", "........www.", ".......www..", "......www...", ".....www....", "..u.www.....", "...uww......", "...uu.......", "..u.uu......", ".u..........", "............", "............"],
	"i_defend": ["............", ".bbbbbbbbbb.", ".bllllllllb.", ".blbbbbbblb.", ".blbbbbbblb.", ".blbbbbbblb.", "..blbbbblb..", "..blbbbblb..", "...blbblb...", "....bllb....", ".....bb.....", "............"],
	"i_buff": ["............", ".....nn.....", "....nnnn....", "...nnnnnn...", "..nnnnnnnn..", ".....nn.....", ".....nn.....", ".....nn.....", ".....nn.....", "............", "............", "............"],
	"i_debuff": ["............", ".....pp.....", ".....pp.....", ".....pp.....", ".....pp.....", "..pppppppp..", "...pppppp...", "....pppp....", ".....pp.....", "............", "............", "............"],
	"i_glitch": ["............", "...mmmmm....", "..m.....m...", ".m..ccc..m..", ".m.c...c.m..", ".m.c.m.c.m..", ".m.c..mc.m..", ".m..ccc..m..", "..m.....m...", "...mmmmm....", "............", "............"],
	"i_sleep": ["............", ".......cccc.", ".........c..", "........c...", ".......cccc.", "..cccc......", "....c.......", "...c........", "..cccc......", "............", "............", "............"],
	"i_unknown": ["............", "...gggggg...", "..gg....gg..", "........gg..", "......ggg...", ".....gg.....", ".....gg.....", "............", ".....gg.....", ".....gg.....", "............", "............"],
	# statuses (8x8)
	"s_strength": ["...rr...", "..rrrr..", ".rrrrrr.", "...rr...", "...rr...", "...rr...", "..rrrr..", "........"],
	"s_dex": ["..bbbb..", ".bllllb.", ".blbblb.", ".blbblb.", "..blbb..", "...bb...", "........", "........"],
	"s_weak": ["........", ".gg..gg.", "..gggg..", "...gg...", "..gggg..", ".gg..gg.", "........", "........"],
	"s_vuln": ["...yy...", "..yrry..", ".yrrrry.", ".yrrrry.", "..yrry..", "...yy...", "........", "........"],
	"s_hold": ["..cccc..", ".c....c.", "c..c...c", "c..ccc.c", "c......c", ".c....c.", "..cccc..", "........"],
	"s_resist": ["........", "......n.", ".....nn.", "n...nn..", "nn.nn...", ".nnn....", "..n.....", "........"],
	"s_paper": [".vvvvv..", ".vVVVvv.", ".vvvvvv.", ".vVVVVv.", ".vvvvvv.", ".vVVVVv.", ".vvvvvv.", "........"],
	"s_counter": ["..uuu...", ".uUUUu..", ".uuuuu..", "...uu...", "....uu..", ".....uu.", "........", "........"],
	# rewrite rule icons reuse a few
	"r_fist": ["............", "...ssss.....", "..sSsSsSs...", "..ssssssss..", "..ssssssss..", "..sssssss...", "...sssss....", "...rrrrr....", "...rrrrr....", "............", "............", "............"],
	"r_shield": ["............", ".bbbbbbbbbb.", ".bllllllllb.", ".blbbrrbblb.", ".blbrrrrblb.", ".blbbrrbblb.", "..blbbbblb..", "...blbblb...", "....bllb....", ".....bb.....", "............", "............"],
	"r_lunch": ["............", "............", "..yyyyyyyy..", ".yoooooooy..", ".ynnnnnnny..", ".yrrrrrrry..", ".yUUUUUUUy..", ".yoooooooy..", "..yyyyyyyy..", "............", "............", "............"],
	"r_loop": ["............", "...ccccc....", "..c.....c...", ".c.......c..", ".c.......c..", ".c.....ccccc", ".c......ccc.", "..c......c..", "...ccccc....", "............", "............", "............"],
	"r_paper": ["..vvv.......", "..vVvv......", "..vvvv.vvv..", "..vVVvvVvv..", "..vvvvvvvv..", "......vVVv..", "..vvv.vvvv..", "..vVvv......", "..vvvv......", "............", "............", "............"],
	"r_bolt": ["......yy....", ".....yy.....", "....yy......", "...yyyyy....", ".....yy.....", "....yy......", "...yy.......", "..yy........", "............", "............", "............", "............"],
	"r_float": ["............", "....cccc....", "...c....c...", "....cccc....", "............", "....bbbb....", "...bbbbbb...", "...bbbbbb...", "....bbbb....", "............", "....c..c....", "............"],
	"r_cup": ["............", "...c.c......", "....c.c.....", "..wwwwwww...", "..wUUUUUwww.", "..wUUUUUw.w.", "..wUUUUUwww.", "..wUUUUUw...", "...wwwww....", "..ggggggg...", "............", "............"],
	"r_gear": ["............", ".....gg.....", "..g.gggg.g..", "...gggggg...", "..ggg..ggg..", ".ggg....ggg.", ".ggg....ggg.", "..ggg..ggg..", "...gggggg...", "..g.gggg.g..", ".....gg.....", "............"],
	"r_gavel": ["............", "..uuuuu.....", ".uUUUUUu....", ".uuuuuuu....", "....uu......", ".....uu.....", "......uu....", ".......uu...", "............", ".UUUUUUUUU..", "............", "............"],
	"r_spiral": ["............", "..mmmmmmm...", ".m.......m..", ".m.mmmmm.m..", ".m.m...m.m..", ".m.m.m.m.m..", ".m.m.mmm.m..", ".m.m.....m..", ".m.mmmmmmm..", ".m..........", "..mmmmmmmm..", "............"],
	"r_sun": [".....y......", "..y..y..y...", "...y...y....", "....yyy.....", ".yy.yyyy.yy.", "....yyy.....", "...y...y....", "..y..y..y...", ".....y......", "............", "............", "............"],
	# relic icons
	"i_lanyard": ["..b......b..", "...b....b...", "....b..b....", ".....bb.....", "...vvvvvv...", "...vGGGGv...", "...vGwwGv...", "...vGGGGv...", "...vvvvvv...", "...v?..vv...", "...vvvvvv...", "............"],
	"i_mug": ["............", "............", "..wwwwwww...", "..wrrrrrwww.", "..wrwwwrw.w.", "..wrrrrrwww.", "..wrrrrrw...", "...wwwww....", "............", "............", "............", "............"],
	"i_ink": ["............", "............", "..UUUUUUUU..", ".UrrrrrrrrU.", ".UrRRRRRRrU.", ".UrrrrrrrrU.", ".UUUUUUUUUU.", "............", "............", "............", "............", "............"],
	"i_crystal": ["............", ".....m......", "....mmm.....", "...mmcmm....", "..mmcccmm...", "..mmcccmm...", "...mmcmm....", "....mmm.....", ".....m......", "............", "............", "............"],
	"i_union": ["............", ".nnnnnnnnnn.", ".nwwwwwwwwn.", ".nwnnnwwwwn.", ".nwnnnwggwn.", ".nwwwwwwwwn.", ".nwggggggwn.", ".nnnnnnnnnn.", "............", "............", "............", "............"],
	"i_pad": ["............", "..yyyyyyyy..", "..yYYYYYYy..", "..yyyyyyyy..", "..yYYYYYYy..", "..yyyyyyyy..", "..yYYYYYYy..", "..yyyyyyyy..", "............", "............", "............", "............"],
	"i_form": ["............", "..vvvvvvvv..", "..vrrvvvvv..", "..vvvvvvvv..", "..vbbbbbvv..", "..vvvvvvvv..", "..vbbbbvvv..", "..vvvvvvrv..", "..vvvvvvvv..", "............", "............", "............"],
	"i_manual": ["............", "..pppppppp..", "..pPPPPPPpw.", "..pPyyyyPpw.", "..pPPPPPPpw.", "..pPPPPPPpw.", "..pPPPPPPpw.", "..pppppppp..", "............", "............", "............", "............"],
	"i_plane": ["............", "..........w.", "........wwg.", "......wwwg..", "....wwwwg...", "..wwwwwg....", "....wgwg....", ".....wg.....", "......g.....", "............", "............", "............"],
	"i_folder": ["............", "..YYYY......", ".YyyyyYYYYY.", ".Yyyyyyyyyy.", ".Yyyyyyrryy.", ".Yrrrrrrrry.", ".Yyyyyyrryy.", ".Yyyyyyyyyy.", ".YYYYYYYYYY.", "............", "............", "............"],
	"i_mousepad": ["............", "............", "..bbbbbbbb..", ".bllllllllb.", ".bllggglllb.", ".bllgwglllb.", ".bllgggllb..", ".bllllllllb.", "..bbbbbbbb..", "............", "............", "............"],
	"i_cactus": ["............", ".....n......", ".n..nNn.....", ".nn.nNn..n..", ".Nn.nNn.nn..", ".NnnnNnnnN..", "....nNn.....", ".....N......", "...UUUUU....", "...uuuuu....", "....uuu.....", "............"],
	"i_chip": ["............", "..g.g.g.g...", ".DDDDDDDDD..", ".DmmmmmmmD.g", "gDmcccccmD..", ".DmcmmmcmD.g", "gDmcccccmD..", ".DmmmmmmmD..", ".DDDDDDDDD..", "..g.g.g.g...", "............", "............"],
	"i_log": ["............", "..vvvvvvv...", ".vVVVVVVVv..", ".vrrvrrrrv..", ".vVVVVVVVv..", ".vrrrvrrrv..", ".vVVVVVVVv..", ".vrrrrvrrv..", ".vVVVVVVVv..", "..vvvvvvv...", "............", "............"],
	"i_cord": ["............", "........yy..", "....dddyy...", "...d...yy...", "..d.........", ".d....GGG...", ".d...GGGGG..", "..ddGGGGG...", "......GGG...", "............", "............", "............"],
	"i_plug": ["............", "...g..g.....", "...g..g.....", "..wwwwww....", "..wnnnnw....", "..wnwwnw....", "..wnnnnw....", "..wwwwww....", "....dd......", "....dd......", "............", "............"],
	"i_cat": ["............", "..w....w....", "..ww..ww....", "..wwwwww....", "..wewwew....", "..wwqqww....", ".ywwwwwwy...", ".yrwwwwry...", "..wwwwww....", "..ww..ww....", "............", "............"],
	"i_badge": ["............", "...rrrrr....", "..ryyyyyr...", ".ryyrryyyr..", ".ryyyrryyr..", ".ryyrryyyr..", "..ryyyyyr...", "...rrrrr....", "...b...b....", "..bb...bb...", "............", "............"],
	"i_drink": ["............", "....cc......", "...wwww.....", "...wccw.....", "...wnnw.....", "...wnnw.....", "...wnyw.....", "...wnnw.....", "...wnnw.....", "...wwww.....", "............", "............"],
	"i_stapler": ["............", "............", "..yyyyyyyyy.", ".yYYYYYYYYy.", ".yyyyyyyyyy.", "...w........", "..yyyyyyyy..", ".yYYYYYYYYy.", ".yyyyyyyyyy.", "............", "............", "............"],
}

static var _cache: Dictionary = {}

static func has_sprite(id: String) -> bool:
	return SPRITES.has(id) or ICONS.has(id)

static func _grid(id: String) -> Array:
	if HD.SPRITES.has(id):
		return HD.SPRITES[id]
	if SPRITES.has(id):
		return SPRITES[id]
	if ICONS.has(id):
		return ICONS[id]
	return ICONS["i_unknown"]

## Returns texture for sprite/icon id. mode: "" normal, "flash" (white silhouette), "ghost" (semi transparent).
static func tex(id: String, mode: String = "", outline: bool = true) -> Texture2D:
	var key := "%s|%s|%s" % [id, mode, outline]
	if _cache.has(key):
		return _cache[key]
	var grid := _grid(id)
	var h := grid.size()
	var w := 0
	for row in grid:
		w = maxi(w, row.length())
	var pad := 1 if outline else 0
	var img := Image.create(w + pad * 2, h + pad * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var solid := {}
	for y in h:
		var row: String = grid[y]
		for x in row.length():
			var ch := row[x]
			if ch == "." or ch == " ":
				continue
			var col := Color(PAL.get(ch, HD.EXTRA_PAL.get(ch, "ff00ff")))
			if ch == "?":
				col = Color(PAL["r"])
			if mode == "flash":
				col = Color(1, 1, 1, 1)
			elif mode == "ghost":
				col.a = 0.82
			img.set_pixel(x + pad, y + pad, col)
			solid[Vector2i(x + pad, y + pad)] = true
	if outline:
		var oc := OUTLINE if mode != "flash" else Color(1, 1, 1, 1)
		for p in solid.keys():
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and not solid.has(q):
					img.set_pixelv(q, oc)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

static func size_of(id: String) -> Vector2i:
	var grid := _grid(id)
	var w := 0
	for row in grid:
		w = maxi(w, row.length())
	if HD.SPRITES.has(id):
		return Vector2i(ceili((w + 2) / 2.0), ceili((grid.size() + 2) / 2.0))
	return Vector2i(w + 2, grid.size() + 2)

static func is_hd(id: String) -> bool:
	return HD.SPRITES.has(id)

## Writes every sprite/icon to PNG (for the art asset deliverable / store screenshots).
static func export_all(dir: String, scale: int = 4) -> int:
	DirAccess.make_dir_recursive_absolute(dir)
	var n := 0
	for id in SPRITES.keys() + ICONS.keys():
		var img: Image = tex(id).get_image()
		img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
		img.save_png(dir.path_join(id + ".png"))
		n += 1
	return n
