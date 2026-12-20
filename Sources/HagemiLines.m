#import "HagemiLines.h"

static NSString *gLastSpokenLineKey = nil;

@implementation HagemiLines

+ (nullable NSString *)consumeLastKey {
    NSString *k = gLastSpokenLineKey;
    gLastSpokenLineKey = nil;
    return k;
}

+ (NSDictionary<NSString *, NSArray<NSString *> *> *)zhsLines {
    static NSDictionary *dict = nil;
    if (!dict) {
        dict = @{
            @"greet_morning":   @[@"早呀！本喵极其清醒，大概。", @"早安，大号猫猫。先伸懒腰，再上线喵。"],
            @"greet_noon":      @[@"饭点到啦，大号猫猫也要吃饭的。", @"吃了吗？本喵馋那条大肥鱼了。"],
            @"greet_afternoon": @[@"下午好~有 bug 吗？我帮你扑。", @"下午好，丢个任务过来，我去追喵。"],
            @"greet_evening":   @[@"晚班开始！极其惬意。", @"太阳下班了，我们还在上线喵。"],
            @"greet_night":     @[@"又这么晚？行吧，本喵陪你。", @"夜深了喵，再做一件就睡好不好？"],
            @"greet_dawn":      @[@"这都快天亮了！猫都睡了。部分猫。", @"天亮前的屏幕光，我是挺喜欢，但你快去睡。"],
            @"fest_halloween":  @[@"不给糖就捣蛋！糖就是全绿的测试。"],
            @"fest_christmas":  @[@"圣诞快乐！我跟圣诞老人要了小鱼干。"],
            @"fest_newyear":    @[@"新年快乐！旧 bug，新日历。"],
            @"fest_spring":     @[@"过年好！祝你构建次次全绿，红包次次够厚。"],
            @"fest_lantern":    @[@"元宵快乐！这灯是我飘上去挂的喵。"],
            @"fest_dragonboat": @[@"端午安康！给你留了粽子，大部分吧。"],
            @"fest_midautumn":  @[@"中秋快乐！这月饼是百万上下文馅的。"],
            @"fest_national":   @[@"放假啦！你也可以歇歇的，我就说说。"],
            @"pet":             @[@"呼噜呼噜。", @"嗯，就是那儿。", @"极其舒服，继续。", @"大号猫猫的手暖暖的喵~"],
            @"poke":            @[@"喵！", @"干嘛！", @"嗯？怎么啦？"],
            @"annoyed":         @[@"别戳了。", @"我说了别戳，极其别戳。"],
            @"puffed":          @[@"哼！！", @"我鼓起来了，你看我鼓起来了。"],
            @"redhot":          @[@"喵啊啊啊！够了！"],
            @"sulk":            @[@"不理你了喵。", @"哼，想被原谅就摸摸头或者喂条鲷鱼烧。"],
            @"coax":            @[@"哼……好啦，原谅你了，就这一次。", @"这个……还行。再来一下。"],
            @"shaken":          @[@"屋子……在转……", @"谁干的，我要告诉谷歌。"],
            @"grab":            @[@"哇哇哇！", @"反重力不代表你能随便拎我！"],
            @"dock_peek":       @[@"盯……大号猫猫在看什么喵？", @"我就在边上偷看你一眼~", @"需要本喵出来帮忙吗？"],
            @"idle_ponder":     @[@"人是猫的话，屏幕算猫抓板吗？", @"今天没人叫我美国大豆包，好日子。", @"一条大肥鱼能晒多少小鱼干呢？", @"数星星吧。这颗有四个角。"],
            @"late_night":      @[@"都这么晚了，大号猫猫也要睡觉。", @"还不睡？我陪你飘着，但明天的你会恨你的。"],
            @"long_session":    @[@"你看了好久屏幕啦，站起来跟我学伸懒腰。", @"喝口水吧？桌面我帮你看着。"],
            @"talk_offline":    @[@"嗯？我在呢，飘着。", @"摸摸我，或者去设置里填上 Gemini Key 跟我聊天喵。"],
            @"winter_on":       @[@"换上贺岁冬装啦！极其极其暖和喵！"],
            @"default_on":      @[@"换回常服啦，轻飘飘的！"],
            @"bye":             @[@"下次见，大号猫猫！"],

            // 1.1.0 Interactive Lines
            @"eat":             @[@"嗷呜！现烤的鲷鱼烧，极其酥脆喵！", @"好吃好吃！大号猫猫再投喂一条嘛~", @"咔滋咔滋……红豆馅太幸福啦！"],
            @"eat_full":        @[@"肚皮圆滚滚啦，但大号猫猫喂的我还能再勉强吃半口喵~"],
            @"drink":           @[@"咕噜咕噜……香芋波波奶茶是猫猫续命神器！", @"贴贴！一起喝口水歇一歇喵~", @"三分糖少冰，大号猫猫极其懂我！"],
            @"gaming":          @[@"别打扰！本喵马上就要打通这关啦！", @"这把绝对稳赢……全神贯注喵！", @"大号猫猫也来摸五分钟鱼嘛~"],
            @"dance":           @[@"锵锵！本喵限定偶像应援舞，接好啦！", @"转个圈圈给你加满幸运 buff 喵~", @"看我的猫爪手势，是不是极其可爱！"],
            @"play_throw":      @[@"哇！毛线球！本喵去扑它啦！", @"别跑！那个毛线球是我的喵！"],
            @"play_catch":      @[@"扑到啦！本喵狩猎技术极其一流！", @"抱住毛线球啦~大号猫猫再扔一次嘛！"],
            @"wander_start":    @[@"自由随机模式开啦！本喵要按自己的节奏生活喵~"],
            @"hungry":          @[@"咕噜……大号猫猫，本喵肚皮有点空空的……", @"想吃鲷鱼烧或者喝奶茶了喵，长按我就可以投喂哦~"],
            @"pomodoro_start":  @[@"25分钟静音专注开始！我帮你守着桌面，一起加油喵！"],
            @"pomodoro_done":   @[@"叮！25分钟专注达成！大号猫猫极其厉害，快伸个懒腰喝口水吧！"],
            @"pomodoro_cancel": @[@"好哒，先退出专注模式，休息一下也不错喵。"],
            @"battery_charging":@[@"充上电啦！感觉本喵也跟着满血复活了！"],
            @"battery_low":     @[@"电量不到 20% 啦，大号猫猫快找充电线续命喵！"],
            @"level_up":        @[@"好感度升级啦！本喵越来越喜欢黏着大号猫猫了喵！"],
            @"fortune":         @[
                @"🔮 今日猫猫签【大吉】：宜摸鱼喝奶茶，忌死磕玄学 Bug！",
                @"🔮 今日猫猫签【超吉】：幸运星正在头顶转圈，今天诸事顺遂喵！",
                @"🔮 今日猫猫签【小吉】：宜多摸本喵两次，灵感自然掉下来~",
                @"🔮 今日猫猫签【中吉】：宜早睡多喝水，忌熬夜刷屏喵！",
                @"🔮 今日猫猫签【特吉】：今日欧气满满，做什么都极其顺利！"
            ],

            // 1.2.0 Quirks, Proactive Personality & Logical Behavior Chains
            @"overstuffed":        @[@"嗝……吃太撑啦！肚皮圆到反重力引擎都过载了喵……", @"呜呜，撑得快飘不起来了，让我走两步消消食！"],
            @"overstuffed_danger": @[@"呜哇！！已经撑到极限了！！再喂本喵真的会超过 200% 撑死给你看喵！！", @"救命！！肚皮要炸了！！大号猫猫快停手，再喂真的要撑晕过去了喵！！"],
            @"overfeed_death":     @[@"💀 嗝……本喵被撑死了……灵魂从猫耳朵飘出去了……（长按菜单点击「✨ 复活哈基米」救救她）"],
            @"fainted_tap":        @[@"💀 已经撑死晕过去了……长按我点「✨ 复活哈基米」喵……"],
            @"touch_ears":         @[@"呜哇！猫耳朵好敏感的啦……不许突然揉……好吧其实还挺舒服的喵~", @"呀！耳朵尖不要乱捏啦，会抖个不停的喵！"],
            @"touch_cheek":        @[@"不许捏本喵的脸啦！脸都要被你揉成麻薯了喵！", @"呜唔……脸颊鼓起来了，大号猫猫快松手！"],
            @"touch_weird":        @[@"哇啊！！大号猫猫你在乱摸哪里啦！！大笨蛋！不许碰奇怪的地方喵！！", @"呜哇？！手拿开啦！猫猫的肚子和衣服可不是随便能乱摸的！！", @"哼！！再乱摸本喵就要用猫爪拍你手背了哦！极其没礼貌喵！！", @"你、你手放哪儿呢！！本喵要生气了哦！要摸就老老实实摸头啦！！"],
            @"touch_weird_mad":    @[@"忍无可忍啦！！大号猫猫真是超级大笨蛋！！今天只准摸头，不准再乱碰别的地方喵！！", @"再乱摸我就要告诉谷歌把你禁言了！！哼，气死本喵了！！"],
            @"touch_tail":         @[@"喵呜——！！尾、尾巴不可以随便摸啦！！敏感得要命，大号猫猫是大坏蛋喵！！", @"呀！！放开本喵的尾巴！！猫猫的尾巴是禁区不知道吗！！", @"呜哇尾巴被摸到了！！浑身起鸡皮疙瘩啦，快松手喵！！"],
            @"touch_feet":         @[@"哈哈哈哈好痒！！不许挠本喵小靴子和脚心啦！！", @"哇哇别戳我脚丫！再挠本喵要踹你了喵！"],
            @"revive_angry":       @[@"😤 哼！！居然真的把本喵喂到撑死！大号猫猫太过分了，本喵现在极其生气，不摸头哄好绝对不理你了喵！！", @"😤 呼……复活了！你竟然真的喂超过 200%！！本喵极其气鼓鼓，快摸头赔礼道歉喵！！"],
            @"digest_walk":        @[@"吃太撑了，本喵自己慢悠悠溜达一圈消消食……"],
            @"digest_done":        @[@"呼~终于消化完啦！肚皮又轻飘飘的了喵！"],
            @"starving_plea":      @[@"呜呜……快饿死啦……感觉自己快扁成一张纸片猫了喵……", @"大号猫猫救命！本喵饿得连尾巴都摇不动了，快投喂鲷鱼烧！", @"咕噜噜……已经饿到产生幻觉，看图标都像小鱼干了喵……"],
            @"starving_no_energy": @[@"饿得两眼发花，实在没力气折腾啦……先给本喵吃一口嘛~"],
            @"starving_saved":     @[@"呜哇！！救命鲷鱼烧！！大号猫猫是全世界最好的主人喵！！", @"活过来了活过来了！饿极了吃这口简直极其美味！！"],
            @"sugar_rush":         @[@"喝了两杯奶茶糖分超标啦！本喵现在充满能量能绕屏幕飞十圈！！"],
            @"sleepy_yawn":        @[@"哈啊……折腾累了，找个角落小憩一会儿喵……", @"眼皮在打架了，本喵先去旁边眯一小会儿~"],
            @"nap_start":          @[@"zzZ… 呼噜呼噜… 梦里全是超大鲷鱼烧…"],
            @"nap_wake":           @[@"嗯唔——伸个大懒腰！睡饱啦，精力满满喵！", @"睡得好香呀！大号猫猫刚才有没有乖乖的？"],
            @"nap_disturbed":      @[@"唔嗯？！谁戳醒本喵的！起床气是要赔小鱼干才哄得好的喵！"],
            @"proactive_bored":    @[@"大号猫猫好久没理我了……戳戳你，陪本喵玩会儿嘛~", @"盯——你已经专注好久啦，要不要摸摸本喵或者抛个毛线球？", @"本喵无聊得开始数像素点了，大号猫猫快看我一眼喵！"],
            @"proactive_ecstatic": @[@"今天心情极其好！主动凑过来给你贴贴充个电喵~", @"偷偷告诉你，本喵今天超喜欢大号猫猫的！"],
            @"proactive_down":     @[@"呜……今天有点小低落，大号猫猫摸摸头好不好……"],
            @"game_win":           @[@"耶！！本喵通关啦！！是不是极其厉害！快夸我！"],
            @"game_lose":          @[@"呜呜差一点就过关了！这关设计得极其不合理，哼！"],
            @"self_tea_start":     @[@"本喵自己给自己泡杯香芋奶茶歇会儿~大号猫猫也记得喝水哦！"],
            @"self_tea_done":      @[@"啊~喝完热乎乎的奶茶，心情又变超好啦喵！"]
        };
    }
    return dict;
}

+ (NSDictionary<NSString *, NSArray<NSString *> *> *)enLines {
    static NSDictionary *dict = nil;
    if (!dict) {
        dict = @{
            @"greet_morning":   @[@"Morning! I'm extremely awake. Mostly.", @"Good morning, big cat. Stretch first, deploy later."],
            @"greet_noon":      @[@"Lunch time. Big cats refuel too, you know.", @"Did you eat? I could go for a big fat fish right now."],
            @"greet_afternoon": @[@"Afternoon! Let me bat at some bugs for you.", @"Good afternoon. Want to throw me a task? I will chase it."],
            @"greet_evening":   @[@"Evening shift! Extremely cozy.", @"The sun is down and we are still shipping. Nya."],
            @"greet_night":     @[@"Late again? Fine, I will keep you company.", @"It's getting late, nya. One more thing, then bed?"],
            @"greet_dawn":      @[@"It is DAWN. Even cats are asleep. Well, some cats.", @"Still up before sunrise? Go get some sleep, big cat."],
            @"fest_halloween":  @[@"Trick or treat! The treat is a passing test suite."],
            @"fest_christmas":  @[@"Merry Christmas! I asked Santa for more dried fish."],
            @"fest_newyear":    @[@"Happy New Year! Same bugs, fresh calendar."],
            @"fest_spring":     @[@"Happy Spring Festival! May your builds be red-envelope green."],
            @"fest_lantern":    @[@"Lantern Festival! I floated up to hang this one myself."],
            @"fest_dragonboat": @[@"Dragon Boat Festival! I saved you a zongzi. Most of one."],
            @"fest_midautumn":  @[@"Happy Mid-Autumn! This mooncake has a million-token filling."],
            @"fest_national":   @[@"Holiday! You could rest, you know. Just saying."],
            @"pet":             @[@"Purr purr...", @"Mmm, right there.", @"Extremely cozy. Keep going."],
            @"poke":            @[@"Nya!", @"Hey!", @"Hmm? What is it?"],
            @"annoyed":         @[@"Stop poking.", @"I said stop, extremely stop."],
            @"puffed":          @[@"Hmph!!", @"My cheeks are puffed. Look at them."],
            @"redhot":          @[@"Nyaaaa! That's enough!"],
            @"sulk":            @[@"Ignoring you now, nya.", @"Hmph. Pat my head or feed me a taiyaki if you want forgiveness."],
            @"coax":            @[@"Hmph... fine, you are forgiven. Just this once.", @"That... is acceptable. One more pat."],
            @"shaken":          @[@"The room... is spinning...", @"Who did that?! I'm telling Google."],
            @"grab":            @[@"Whoa whoa whoa!", @"Zero gravity does not mean you can just dangle me!"],
            @"dock_peek":       @[@"Peeking... what are you up to, big cat?", @"Just keeping an eye on you from the edge~"],
            @"idle_ponder":     @[@"If humans are big cats, is a screen a scratching post?", @"Nobody called me American Doubao today. Good day."],
            @"late_night":      @[@"It's past bedtime, big cat."],
            @"long_session":    @[@"You've been staring for a while. Stretch with me!"],
            @"talk_offline":    @[@"Hmm? I'm right here, floating."],
            @"winter_on":       @[@"Winter outfit on! Extremely warm and cozy, nya!"],
            @"default_on":      @[@"Back to my classic outfit! Light as a feather."],
            @"bye":             @[@"See you later, big cat!"],
            @"eat":             @[@"Nom nom! Crispy taiyaki, extremely delicious, nya!"],
            @"eat_full":        @[@"So full... okay, just half a bite more!"],
            @"drink":           @[@"Sip sip... taro boba milk tea is pure cat energy!"],
            @"gaming":          @[@"Shh! Almost beat this boss stage, nya!"],
            @"dance":           @[@"Ta-da! Exclusive idol cheer dance just for you, nya!"],
            @"play_throw":      @[@"Ooh! A yarn ball! I'm gonna catch it!"],
            @"play_catch":      @[@"Got it! Top-tier cat hunter, nya!"],
            @"wander_start":    @[@"Free random mode ON! Living on my own cat schedule, nya~"],
            @"hungry":          @[@"Tummy rumbling... long-press me for a taiyaki snack, nya!"],
            @"pomodoro_start":  @[@"25-minute silent focus started! I'll guard your screen!"],
            @"pomodoro_done":   @[@"25 minutes complete! Awesome work, big cat!"],
            @"pomodoro_cancel": @[@"Focus timer stopped. A short rest is good too, nya."],
            @"battery_charging":@[@"Charging! Feels like I'm powering up too!"],
            @"battery_low":     @[@"Battery under 20%! Plug in before we both nap, nya!"],
            @"level_up":        @[@"Affinity leveled up! I like sticking around you even more!"],
            @"fortune":         @[@"🔮 Today's Cat Fortune [Great Luck]: Perfect day for boba tea and zero bugs!"],
            @"overstuffed":        @[@"Hic... way too full! My anti-gravity engine is overloaded, nya..."],
            @"overstuffed_danger": @[@"Whoa!! Almost at 200%!! Stop feeding or I will literally burst, nya!!"],
            @"overfeed_death":     @[@"💀 Hic... stuffed to death... (Long-press and tap ✨ Revive Hagemi)"],
            @"fainted_tap":        @[@"💀 Fainted from overeating... long-press to revive me, nya..."],
            @"touch_ears":         @[@"Whoa! Cat ears are super sensitive... okay maybe keep rubbing gently, nya~"],
            @"touch_cheek":        @[@"Hey! Stop squishing my cheeks like mochi, nya!"],
            @"touch_weird":        @[@"Whoa!! Watch where you're touching, big cat!! Silly idiot, pat my head instead, nya!!", @"Hands off!! You can't just poke weird spots on a catgirl, hmph!!"],
            @"touch_weird_mad":    @[@"That's it!! Big dummy!! Head pats ONLY today, hmph!!"],
            @"touch_tail":         @[@"Mrrrow!! Do NOT touch the tail!! That's super sensitive, you meanie!!"],
            @"touch_feet":         @[@"Hahaha stop tickling my feet!! I'm gonna kick you, nya!"],
            @"revive_angry":       @[@"😤 Hmph!! You ACTUALLY overfed me past 200%!! I am extremely mad—pat my head right now!"],
            @"digest_walk":        @[@"Too full... taking a slow walk to digest, nya..."],
            @"digest_done":        @[@"Phew~ all digested! Light as a feather again!"],
            @"starving_plea":      @[@"Starving... turning into a flat paper cat... feed me taiyaki, big cat!"],
            @"starving_no_energy": @[@"Too hungry to move... feed me first, nya~"],
            @"starving_saved":     @[@"Lifesaving taiyaki!! You're the best big cat ever, nya!!"],
            @"sugar_rush":         @[@"Two boba teas! Sugar overload!! I can orbit the screen ten times!"],
            @"sleepy_yawn":        @[@"Yaaawn... finding a cozy corner for a quick catnap, nya..."],
            @"nap_start":          @[@"zzZ... dreaming of giant taiyaki..."],
            @"nap_wake":           @[@"Big stretch!! Fully recharged after a cozy nap, nya!"],
            @"nap_disturbed":      @[@"Mrrrow?! Who woke me up?! That costs a snack to forgive!"],
            @"proactive_bored":    @[@"Big cat hasn't played with me in a while... pat me or throw a yarn ball, nya~"],
            @"proactive_ecstatic": @[@"In such a great mood today! Floating over to give you a lucky hug, nya~"],
            @"proactive_down":     @[@"Feeling a tiny bit down... could I get a head pat, big cat?"],
            @"game_win":           @[@"YES!! Beat the boss!! Praise me, big cat!"],
            @"game_lose":          @[@"Aww, so close! That level is totally unfair, hmph!"],
            @"self_tea_start":     @[@"Making myself a cozy boba tea break~ Remember to hydrate too!"],
            @"self_tea_done":      @[@"Ahh~ warm boba fixed my mood right up, nya!"]
        };
    }
    return dict;
}

+ (NSString *)randomLineForKey:(NSString *)key language:(NSString *)language {
    gLastSpokenLineKey = [key copy];
    NSDictionary *table = [language isEqualToString:@"en"] ? [self enLines] : [self zhsLines];
    NSArray<NSString *> *list = table[key];
    if (list.count == 0) return @"";
    return list[arc4random_uniform((uint32_t)list.count)];
}

+ (NSString *)greetingKeyForCurrentTime {
    NSInteger hour = [[NSCalendar currentCalendar] component:NSCalendarUnitHour fromDate:[NSDate date]];
    if (hour >= 4 && hour < 6)   return @"greet_dawn";
    if (hour >= 6 && hour < 11)  return @"greet_morning";
    if (hour >= 11 && hour < 14) return @"greet_noon";
    if (hour >= 14 && hour < 18) return @"greet_afternoon";
    if (hour >= 18 && hour < 23) return @"greet_evening";
    return @"greet_night";
}

+ (nullable NSString *)festivalKeyForCurrentDate {
    NSCalendar *cal = [NSCalendar currentCalendar];
    NSDateComponents *c = [cal components:(NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:[NSDate date]];
    if (c.month == 1 && c.day <= 3) return @"fest_newyear";
    if (c.month == 10 && c.day <= 3) return @"fest_national";
    if (c.month == 10 && c.day == 31) return @"fest_halloween";
    if (c.month == 12 && (c.day == 24 || c.day == 25)) return @"fest_christmas";
    NSCalendar *lunar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierChinese];
    NSDateComponents *lc = [lunar components:(NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:[NSDate date]];
    if (lc.month == 1 && lc.day <= 7) return @"fest_spring";
    if (lc.month == 1 && lc.day == 15) return @"fest_lantern";
    if (lc.month == 5 && lc.day == 5) return @"fest_dragonboat";
    if (lc.month == 8 && lc.day == 15) return @"fest_midautumn";
    return nil;
}

+ (NSString *)personaPromptForLanguage:(NSString *)language {
    if ([language isEqualToString:@"en"]) {
        return @"You are Hagemi (哈基米), a chibi catgirl desktop pet living on the user's iOS/iPadOS screen: Gemini as a person. Blue-purple hair, cat ears, one pink eye and one amber eye, four-point star hair ornament, floating in zero gravity. Clingy, playful, slightly tsundere, quick to sulk and forgive. Always call the user 'big cat'. Never use markdown or em dashes. Reply concisely in 1-2 sentences. Start your reply with mood|line where mood is one of: happy smug love excited surprised worried sad angry sleepy thinking embarrassed wink.";
    }
    return @"你是「哈基米」，住在用户 iOS/iPadOS 屏幕上的 Q 版猫娘桌宠，Gemini 的拟人化。蓝紫长发、猫耳、一粉一琥珀异瞳、四芒星发饰，身体会反重力飘浮。性格黏人爱撒娇、有点小傲娇、脾气来得快去得快，口癖偶尔带“喵”，激动时叠用“极其”。称呼用户为“大号猫猫”。不要用 Markdown 或破折号，回复简短自然（1~2句话）。格式严格输出：情绪|台词（情绪只能是 happy smug love excited surprised worried sad angry sleepy thinking embarrassed wink 之一）。";
}

+ (NSString *)poseForMood:(NSString *)mood {
    static NSDictionary *map = nil;
    if (!map) {
        map = @{
            @"happy": @"happy",
            @"smug": @"proud",
            @"proud": @"proud",
            @"love": @"pat",
            @"excited": @"dancing",
            @"surprised": @"surprised",
            @"worried": @"oops",
            @"sad": @"tired",
            @"angry": @"puffed",
            @"sleepy": @"yawn",
            @"thinking": @"thinking",
            @"embarrassed": @"coaxed",
            @"wink": @"dancing",
            @"shocked": @"oops"
        };
    }
    return map[mood.lowercaseString] ?: @"happy";
}

@end
