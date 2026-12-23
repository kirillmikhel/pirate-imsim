class_name Barks extends RefCounted
## Everything people say without being asked. Keys are looked up as "<voice>.<key>" then "<key>".
## No line repeats within a minute, whoever says it.

const WORD := "Two white over one"      ## tonight's signal: said aloud at a challenge, shown with the lamps
const REPEAT := 60.0
static var _used := {}                  ## line -> time

static func pick(key: String, voice := "", crew := false) -> String:
	var book: Dictionary = CrewLines.LINES if crew and CrewLines.has(key, voice) else LINES
	var pool: Array = book.get(voice + "." + key, book.get(key, []))
	var best := ""
	var oldest := INF
	var start := randi() % maxi(1, pool.size())
	for i in pool.size():
		var line: String = pool[(start + i) % pool.size()]
		var t: float = _used.get(line, -INF)
		if t == -INF:
			best = line
			oldest = t
			break
		if t < oldest:
			oldest = t
			best = line
	if best == "" or Sea.time - oldest < REPEAT and oldest != -INF:
		return ""
	_used[best] = Sea.time
	return best

static func reset() -> void:
	_used.clear()

const LINES := {
	# --- the ladder ---
	"notice_seen": ["Who's that there?", "Hold hard. Something moved.", "Is that you, Finch?", "Here, who's skulking?", "I saw that. Whatever it was."],
	"notice_heard": ["What was that?", "You hear something?", "That weren't the timbers.", "Hark.", "That's no rat. Not in boots."],
	"notice_dark": ["Something in the dark there.", "Shadows don't walk, do they?", "My eyes are playing tricks."],
	"look_nothing": ["Nothing. Getting old.", "Just the ship talking.", "Rats, belike.", "Cold makes a man hear things."],
	"search": ["Right. Let's have a look at you.", "Come out o' there, and no foolery.", "I'll find you, you know. It's only a ship.", "Somebody's aboard. I'd swear to it."],
	"search_friend": ["You there, with me. Somebody's aboard.", "Lend a hand here. Bring your eyes.", "Come and look with me. I don't like it."],
	"search_join": ["Aye, I'm with you.", "Coming. Which way?", "If it's the cook again, I'll swing for him."],
	"search_on": ["Not here.", "Look behind the casks.", "Try the corners. They always try the corners.", "Come on out. It's cold and I'm tired."],
	"search_end": ["Gone, or never here. I'll keep an eye open.", "Nothing. I'll not sleep, though.", "Rats. Great big rats with shoes on.", "Leave it. But stay sharp."],
	"unsettled": ["I still don't like it.", "Keep your eyes about you tonight.", "Something's off. I feel it in my teeth."],
	"hostile": ["There! Pirate aboard!", "Stand where you are!", "Got you, you dog!", "Boarder! Here, to me!"],
	"hostile_false": ["You're no navy man!", "That coat's never yours!", "Liar! To me, lads, to me!"],
	"hostile_again": ["There he goes!", "Here again! This way!", "I see you!"],
	"lost": ["Where'd they go?", "Lost 'em. Spread out.", "They can't have gone far. It's a ship."],
	"shout_alarm": ["Alarm! Alarm! Pirates aboard!", "Turn out! Turn out! We're boarded!", "All hands! Stranger aboard!"],
	"go_bell": ["I'm for the bell! Hold 'em!", "The bell! Somebody ring the bell!", "Hold 'em off, I'll wake the ship!"],
	"rope_cut": ["Rope's cut! Some devil's cut the rope!", "No rope! Then I'll fetch the lieutenant on foot."],
	"tell": ["Sir! Stranger aboard, sir!", "Beg pardon, sir. We've been boarded.", "Sir, wake up, sir! Trouble!"],
	"officer.told": ["Turn out the watch. Every corner of her, now.", "Lanterns! Search her from truck to keel!", "Very well. Double up, and nobody goes alone."],
	"told": ["Aye, I'll keep a weather eye.", "God's teeth. Right you are."],
	"signal_go": ["You, to the lamps. Tell the frigate.", "I'm for the signal lamps!"],
	"bell_heard": ["That's the alarm!", "Bell! Up, up, up!", "Alarm! Where away?"],
	"bell_puzzle": ["Who's at that bell?", "That's no hour I know of.", "Bell's wrong. Who struck that?"],
	"bell_nobody": ["There's nobody there. The bell rang and there's nobody there.", "It rang itself. Lord preserve us, it rang itself.", "Old Tom fell from that yard, you know. Right by that bell."],
	"odd_whistle": ["Who's piping at this hour?", "That's no call of ours."],
	"odd_voice": ["Who's shouting?", "What's all that row?", "Who said that?"],
	"odd_splash": ["Man in the water?", "Something went in the drink.", "That was no fish."],
	"odd_gun": ["Gunfire! Where away?", "Was that ours?", "Guns! Look alive!"],
	# --- odd things seen ---
	"see_body": ["Oh Lord. He's down. He's down!", "Man down here!", "Here, wake up! Wake up, man!"],
	"see_dead": ["He's dead. He's been killed.", "Murder! There's murder done!"],
	"see_cage": ["The cage is open. The cage is open!", "He's out! The prisoner's out!"],
	"see_hook": ["That's no gear of ours. That's a boarding hook.", "Somebody's come up the side."],
	"see_rope": ["Bell rope's been cut. Clean through.", "Ropes don't cut themselves."],
	"see_fire": ["Fire! Fire below!", "Fire! Buckets, all of you!"],
	"see_door": ["I shut that. I know I shut that.", "Who left this open?"],
	"see_hat": ["Whose hat is that? No. No, he's drowned.", "Take it off the wheel. I'll not touch it."],
	"see_blood": ["That's blood. That's fresh blood.", "Somebody's been bleeding."],
	"see_boat": ["Whose boat is that?", "We've no boat out tonight."],
	"see_planks": ["Those planks were nailed this morning.", "She's been opened up. From inside."],
	"see_bound": ["Hold still, I'll cut you loose.", "Who's trussed you up like a goose?"],
	"wake_him": ["Up. Up! What happened?", "Come on, open your eyes. That's it."],
	"woke_hurt": ["My head. Somebody hit me.", "Ugh. Behind. Came from behind.", "Where's the... somebody's aboard!"],
	"officer.asleep_post": ["Asleep on watch! On your feet, man!", "I'll have your grog for a month!"],
	"empty_post": ["Where's he got to? This post should be manned.", "Nobody here. That's not right."],
	# --- identity ---
	"challenge": ["Who goes there? Give the signal.", "Halt a moment. What's the signal tonight?", "I don't know your face. Tonight's signal, if you please."],
	"officer.challenge": ["You. I know every man aboard and I don't know you. Tonight's signal?", "Stand still. The signal, and your ship."],
	"challenge_plain": ["You're no hand of ours. What's your business?", "Far enough. Who sent you?"],
	"accept_word": ["Pass, friend.", "That's the one. Cold night for it.", "Right enough. On you go."],
	"accept_order": ["Admiralty seal and all. Carry on, then.", "Transfer tonight? Nobody tells us anything. He's below."],
	"accept_bluff": ["Off the shore boat? Should've said. Mind the cook.", "New hand, eh? You'll regret it."],
	"reject": ["That's not the signal.", "Wrong answer.", "No. No, I don't think so."],
	"no_answer": ["Cat got your tongue? Hands where I can see 'em.", "Oi! I'm talking to you!"],
	"greet": ["Evening.", "Cold one.", "All quiet?", "Mind how you go.", "Seen the cook? No? Good."],
	"warn_wet": ["You're soaked, man. Been swimming?", "You're dripping on my deck."],
	"warn_blood": ["Is that your blood?", "You're bleeding, mate. Or somebody is."],
	"warn_weapon": ["Put that up. What's the matter with you?", "Who're you planning to stick with that?"],
	"warn_sneak": ["What are you creeping about for?", "Walk like a Christian, will you?"],
	"warn_place": ["You're not meant to be in here.", "This is no place for you, sailor."],
	"warn_body": ["What's happened to him?", "Who's that you've got?"],
	"hail_boat": ["Boat ahoy! What boat is that?", "You in the boat! Keep off!"],
	"man_water": ["There's somebody in the water!", "Man overboard! Whose man?"],
	# --- fighting ---
	"aim": ["Stand or I fire!", "Hold still, damn you!", "Present!"],
	"attack": ["Have at you!", "Down you go!", "Take that!"],
	"hurt": ["Agh!", "You dog!", "I'm cut!"],
	"reload": ["Loading!", "Cover me, I'm loading!"],
	"help": ["Help! Help here!", "To me! For pity's sake, to me!"],
	"flee": ["I'm not dying for four pence a day!", "The devil take this!", "Run! Run!"],
	"surrender": ["Quarter! I ask quarter!", "Enough! Enough. I yield.", "Don't. Please. I've a girl in Deptford."],
	"bargain": ["Wait! You want keys? I've keys. Take them.", "Hold! Let me live and I'll tell you tonight's signal."],
	"talk_word": ["It's two white over one. That's all I know. That's all, I swear."],
	"talk_more": ["The captain keeps the irons' keys on his desk. There. Now let me be.", "Hatch in the captain's cabin goes down to the powder. Nobody watches it."],
	"victory": ["Is he done? He's done.", "Tie him up. Mind his teeth."],
	"swimming_foe": ["He's in the water! Shoot him!", "Overboard! He's gone overboard!"],
	# --- fire ---
	"fire_shout": ["Fire! Fire aboard!", "Fire! Buckets! Buckets!"],
	"fire_bucket": ["Pass it here!", "More water!", "Keep it coming!"],
	"fire_rum": ["It's the rum! Water won't touch it!", "Leave it, leave it, it's spirits burning!"],
	"fire_out": ["She's out. Thank God, she's out."],
	"burning": ["I'm afire! I'm afire!", "Get it off me!"],
	"overboard": ["Over the side! Jump!", "I'll take my chance with the sea!"],
	"swim": ["Throw a line! Somebody!", "Cold! Lord, it's cold!"],
	# --- drink ---
	"rum_find": ["Well now. Who's left you all alone?", "Is that what I think it is?", "Just to keep the chill out."],
	"rum_more": ["And one for the King.", "One for the King's horse.", "To absent friends."],
	"drunk": ["Farewell and adieu to you, Spanish ladies...", "I love this ship. I hate this ship. I love this ship.", "Who's moving the deck?", "You're a good fellow. Whoever you are."],
	"drunk_sleep": ["Jus' rest my eyes.", "Wake me for the hanging."],
	"offered": ["For me? You're a gentleman.", "I shouldn't. Give it here."],
	# --- fear ---
	"fear_dark": ["I'll not go in there without a light.", "You go. I went last time.", "No. Not in the dark. Not tonight."],
	"fear_huddle": ["Mind if I stand with you a while?", "Don't go off. Just stay there.", "Talk to me. Say anything."],
	"fear_omen": ["That's a sign, that is.", "She's an unlucky ship. I said it at Chatham.", "Hush. Whistling up the devil."],
	"fear_leave": ["I'm not stopping here alone. Flog me if you like.", "Hang the post. There's something here."],
	"officer.calm": ["Steady. It's timber and rats, nothing more.", "Belay that talk. Stand by your posts."],
	"relieved": ["That's better. Light and company.", "Thank God for another face."],
	# --- routine ---
	"idle": ["Four hours of this.", "Rain by morning.", "My feet have died.", "Who'd be a sailor."],
	"cook.idle": ["Pease again. They'll weep.", "Touch that ladle and lose the hand.", "Salt beef older than the captain."],
	"cook.notice_heard": ["Paws off the biscuit!", "If that's the ship's cat, there's nothing for you."],
	"take_job": ["Who's got the wheel? Nobody? I've got her.", "Post's empty. I'll stand in."],
	"locked": ["Locked. Of course it is."],
	# --- the prisoner ---
	"prisoner.whimper": ["Who's there? Is it morning? Is it time?", "Don't leave me down here!", "They'll hang us. They'll hang us both."],
	"prisoner.calmed": ["All right. All right. I'm quiet.", "Yes. Breathing. I'm breathing."],
	"prisoner.follow": ["Behind you. Not too fast, it's the leg.", "Lead on. I'll keep up. Mostly."],
	"prisoner.wait": ["Here? You'll come back? Say you'll come back.", "I'll be a barrel. Nobody looks at barrels."],
	"prisoner.freed": ["You're not navy. Oh, thank God, you're not navy.", "Whoever you are, I'm yours. Mind my leg."],
	"prisoner.swim": ["I can't swim far. I told you I can't!", "Don't let go. Don't let go."],
	"prisoner.secret": ["Listen. The silver ship. There's a channel to her, under the fort. I drew it. Keep the chapel over the end of the mole and the guns can't dip low enough.", "Nobody's listening? Good. The silver's not in the chests they show. It's under the bread room. I saw it stowed when I sounded the channel."],
	"prisoner.safe": ["Is that it? Are we away? I'd forgotten the sky did that.", "You've a kind ship. She smells terrible. I love her."],
	"prisoner.lag": ["Wait. Wait, the leg.", "Slower. Please."],
}

## Two people talk to pass the time. `teaches` becomes knowledge for anyone who hears that line. `fact` tells the notebook what it was.
const TALKS := [
	{"id": "word", "lines": [["A", "What's the signal tonight? I've lost it again."], ["B", "Two white over one. And don't bawl it across the deck."], ["A", "Two white over one. What's it mean?"], ["B", "It means you'll be shot if you forget it."]],
		"teaches": {1: "signal_tonight", 2: "signal_tonight"}, "fact": "Tonight's signal: two white over one."},
	{"id": "watch", "lines": [["A", "How long till we're relieved?"], ["B", "Midnight, same as ever. Everyone up at once, treading on each other's feet."], ["A", "Last week I handed my musket to a fellow I'd never seen before."], ["B", "Did he say thank you?"]],
		"teaches": {1: "watch_change"}, "fact": "The watch changes at midnight. The deck will be crowded with faces nobody checks."},
	{"id": "rum", "lines": [["A", "Cook's got the rum stowed right beside the stove."], ["B", "Beside the stove? One spark and we're a bonfire."], ["A", "I offered to move it. Cup at a time."]],
		"teaches": {0: "rum_by_stove"}, "fact": "The rum is stowed beside the stove in the gun room."},
	{"id": "planks", "lines": [["A", "Carpenter ever fix those planks in the cable store?"], ["B", "He leaned a cask on 'em. Says that's fixed."], ["A", "Port side, is it? I could put my boot through."], ["B", "Then you'd drown, and I'd have to write to your mother."]],
		"teaches": {0: "loose_planks", 2: "loose_planks"}, "fact": "There are loose planks in the cable store, on the port side."},
	{"id": "silver", "lines": [["A", "They say our fellow below drew the channel under the fort."], ["B", "What, right up to the silver ship?"], ["A", "That's why it's the fort at five. And the rope after."], ["B", "Poor devil. He asked me for a candle. I gave him one."]],
		"teaches": {0: "prisoner_silver"}, "fact": "The prisoner drew the secret channel to the silver ship. They mean to hang him for it."},
	{"id": "keys", "lines": [["A", "Who's got the keys to the cage?"], ["B", "Captain. On his desk, by his supper."], ["A", "Not on his belt?"], ["B", "He says they spoil the line of the coat."]],
		"teaches": {1: "keys_on_desk"}, "fact": "The cage keys lie on the desk in the captain's cabin."},
	{"id": "hatch", "lines": [["A", "I was sent down for powder. Through the captain's own cabin!"], ["B", "It's the only dry way. Hatch by his bed."], ["A", "He never even woke. Snores like a pump."]],
		"teaches": {1: "cabin_hatch"}, "fact": "A hatch in the captain's cabin leads down to the powder store."},
	{"id": "frigate", "lines": [["A", "Feel safer with the frigate over there."], ["B", "She's a barn door. Can't point near the wind to save her life."], ["A", "She's got thirty guns."], ["B", "Aye. All pointing the wrong way, if you're upwind."]],
		"teaches": {1: "frigate_wind"}, "fact": "The frigate cannot sail close to the wind."},
	{"id": "bell", "lines": [["A", "If anything happens I'm to ring the bell."], ["B", "With that rope? It's held by habit."], ["A", "Then what do I do?"], ["B", "Run and tell the lieutenant, I suppose. Politely."]],
		"teaches": {1: "bell_rope"}, "fact": "If the bell rope goes, the alarm has to travel on foot."},
	{"id": "ghost", "lines": [["A", "You know a man hanged himself in the cable store?"], ["B", "He never. He slipped on an onion."], ["A", "They heard the bell go, after. Nobody near it."], ["B", "Stop it."], ["A", "I'm only saying. An onion."]], "teaches": {}, "fact": ""},
	{"id": "cook", "lines": [["A", "What was that at supper?"], ["B", "Cook says beef."], ["A", "It had a hoof."], ["B", "Well, there you are, then."]], "teaches": {}, "fact": ""},
	{"id": "shore", "lines": [["A", "Shore boat brought new hands this evening."], ["B", "Any good?"], ["A", "One of 'em asked me which end was the front."], ["B", "What'd you tell him?"], ["A", "I said I'd find out."]],
		"teaches": {0: "shore_boat"}, "fact": "New hands came with the shore boat this evening. A stranger might claim to be one."},
]
