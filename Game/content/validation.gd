extends RefCounted

const TRIGGERS := ["sing","arrival","exit","farewell","record","coin","tails","encore","held","wait_exit"]
const OPS := ["gain","draw","steal","beats","discount","return","exit","choose","spin","summon","echo","chorus","revive","lucky","grow","cash","repeat","bounce","copy","finals","boost","cut"]
const SELECTORS := ["","pick","duo","all","others","oldest","neighbors","left"]
const TARGETS := ["","stage","pair","history","opposing","stage_any","played"]


static func valid_set(b:Variant,cards:Dictionary,rules:Dictionary) -> bool:
	if not b is Dictionary or not rules.leads.has(b.get("lead")): return false
	if not b.get("cards") is Array or b.cards.size()!=rules.deck_size: return false
	if b.has("name") and (not b.name is String or b.name.strip_edges()=="" or b.name.length()>24): return false
	if b.has("preset") and not b.preset is String: return false
	if b.has("cover") and not cards.has(b.cover): return false
	if b.has("remix_of") and not b.remix_of is String: return false
	var counts := {}
	for id in b.cards:
		if not cards.has(id): return false
		counts[id] = counts.get(id,0)+1
		if counts[id]>rules.copies: return false
	return true


static func num(d:Dictionary,key:String,lo:int,hi:int) -> bool:
	return d.get(key) is int and d[key]>=lo and d[key]<=hi


static func effect(f:Variant) -> bool:
	if not f is Dictionary or not f.get("op") in OPS: return false
	if f.get("on","sing") not in TRIGGERS or f.get("to","") not in SELECTORS: return false
	if not f.get("when","") in ["","third","first","behind","pair","solo","full"]: return false
	if not f.get("per","") in ["","stage","played"]: return false
	if not f.get("pool","all") in ["singer","record","all"]: return false
	for k in ["flip","price","less","n"]:
		if f.has(k) and not num(f,k,0,20): return false
	if f.op in ["draw","gain","steal","beats","discount","choose","summon","spin","grow","bounce","boost","cut","lucky"] and not num(f,"n",1,20): return false
	if f.has("flip") and f.flip<1: return false
	if f.op=="choose" and (f.n>4 or not f.has("pool")): return false
	if f.op=="summon" and (f.get("pool","singer")!="singer" or f.get("from","") not in ["","deck"]): return false
	if f.op=="lucky" and f.get("on")!="tails": return false
	if f.get("on")=="tails" and f.op!="lucky": return false
	if f.op=="cut" and f.get("on")!="wait_exit": return false
	if f.op=="grow" and f.get("on")!="held": return false
	if f.op=="return" and f.get("on")!="exit": return false
	if f.op=="discount" and not f.get("pool") in ["singer","record"]: return false
	return true


static func check(db) -> Array:
	var r:Dictionary = db.rules
	var issues := []
	for k in ["schema","deck_size","copies","stage_size","start_stage","opening","hand_limit","draw","goal","maximum","effects_limit","starting_player","set_limit"]:
		if not num(r,k,0,200): return ["show."+k]
	if not (r.stage_size in [3,4,5] and r.start_stage<=r.stage_size and r.opening in [3,4,5] and r.deck_size>=2*r.opening and r.deck_size<=20 and r.hand_limit>=r.opening and r.hand_limit<=9 and r.copies>0 and r.maximum>0 and r.maximum<=8 and r.draw>0 and r.goal>0 and r.starting_player<=1 and r.effects_limit>0): return ["show: invalid table dimensions"]
	for k in ["start_beats","bonus_draw","gifts"]:
		if not r.get(k) is Array or r[k].size()!=2: return ["show."+k]
	for i in 2:
		if not r.start_beats[i] is int or r.start_beats[i]<1 or r.start_beats[i]>r.maximum: return ["show.start_beats"]
		if not r.gifts[i] is Array or not r.bonus_draw[i] is int or r.bonus_draw[i]<0: return ["show.gifts"]
		if r.opening+r.gifts[i].size()+r.bonus_draw[i]>r.hand_limit: return ["show.hand_limit"]
		for id in r.gifts[i]:
			if not db.cards.has(id): return ["show.gifts"]
	if not r.get("leads") is Dictionary or r.leads.is_empty() or r.leads.size()>5: return ["show.leads"]
	if not r.get("rivals") is Dictionary or r.rivals.size()>5 or not r.rivals.has(r.get("default_rival")) or not r.rivals.has(r.get("autoplay")): return ["show.rivals"]
	if not r.get("speeds") is Array or r.speeds.is_empty(): return ["show.speeds"]
	for v in r.speeds:
		if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v<=0 or v>8: return ["show.speeds"]
	if not db.sets.has(r.get("default_set")) or r.set_limit < db.sets.size(): return ["show.default_set"]
	for id in db.cards.keys()+r.leads.keys()+db.sets.keys()+r.rivals.keys():
		if not id is String or not id.is_valid_identifier(): return ["id "+str(id)]
	for key in db.sets:
		for lang in db.words:
			if not db.words[lang].get("set."+key) is String: return [lang+".set."+key]
		if not valid_set(db.sets[key],db.cards,r): issues.append("sets."+key)
	for key in r.leads:
		if db.cards.has(key) or not r.leads[key] is Dictionary: return ["lead "+key]
		for lang in db.words:
			if not db.words[lang].get("skill."+key) is String: return [lang+".skill."+key]
	for key in r.rivals:
		for lang in db.words:
			if not db.words[lang].get(key) is String: return [lang+"."+key]
		var bot = r.rivals[key]
		if not bot is Dictionary or not bot.get("sets") is Array or bot.sets.is_empty() or not num(bot,"trials",1,12) or not num(bot,"depth",1,3) or not typeof(bot.get("noise")) in [TYPE_FLOAT,TYPE_INT]: return ["rivals."+key]
		for item in bot.sets:
			if not db.sets.has(item): issues.append("rivals."+key+"/"+str(item))
	var mixer:Dictionary = db.mix
	if not mixer.get("clips") is Dictionary or not mixer.get("shows") is Array or mixer.shows.is_empty() or not mixer.clips.has(mixer.get("menu")) or not typeof(mixer.get("bed")) in [TYPE_INT,TYPE_FLOAT]: return ["mix"]
	for name in mixer.shows:
		if not mixer.clips.has(name): return ["mix."+str(name)]
	if not mixer.get("bpm",{}) is Dictionary: return ["mix.bpm"]
	for key in mixer.get("bpm",{}):
		if typeof(mixer.bpm[key]) not in [TYPE_FLOAT,TYPE_INT] or mixer.bpm[key]<=0: return ["mix.bpm."+key]
	for key in mixer.clips:
		if not key.is_valid_filename() or key.begins_with("."): return ["mix."+key]
		if not typeof(mixer.clips[key]) in [TYPE_FLOAT,TYPE_INT]: return ["mix."+key]
	for k in ["start","deal","enter","play","present","encore","exit","score","spin","skill","swap","heads","choice","think","change","finale","beat","climax","peek"]:
		if typeof(db.tempo.get(k)) not in [TYPE_FLOAT,TYPE_INT] or db.tempo[k]<=0: issues.append("tempo."+k)
	var units := 0
	var tracks := 0
	for key in db.cards.keys()+r.leads.keys():
		var is_card:bool = db.cards.has(key)
		var c = db.cards[key] if is_card else r.leads[key]
		if not is_card and c.has("value"): return ["lead."+key+".value"]
		if not c is Dictionary or not num(c,"cost",0,r.maximum) or not c.get("target","") in TARGETS or not c.get("effects") is Array or not mixer.clips.has(c.get("sound")): return ["cards."+key]
		var art = c.get("art" if is_card else "portrait")
		if not art is String or not art.is_valid_filename() or art.begins_with("."): return ["art."+key]
		if is_card:
			if not c.get("accent") is String or not Color.html_is_valid(c.accent): return ["accent."+key]
			if c.has("value"):
				if not num(c,"value",1,99): return ["value."+key]
				units+=1
			else: tracks+=1
		for fx in c.effects:
			if not effect(fx): return ["effects."+key]
			if fx.get("to","") in ["pick","duo"] and c.get("target","") not in ["stage","pair"]: return ["target."+key]
			if fx.op=="repeat" and c.get("target")!="history": return ["history."+key]
		for lang in db.words:
			for k in ["act."+key, "card."+key if is_card else key]:
				if not db.words[lang].get(k) is String: issues.append(lang+"."+k)
	if units<maxi(2,r.start_stage) or tracks<1: issues.append("pool size")
	for lang in db.words:
		for k in db.words[lang]:
			if not db.words[lang][k] is String: return [lang+"."+k]
	return issues
