--!strict

local LocalizationService = game:GetService("LocalizationService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

type Translation = { en: string, ru: string }
export type Parameters = { [string]: any }

local catalog: { [string]: Translation } = {
	["line.normal.1"] = { en = "Will this take me to the market?", ru = "До рынка доеду?" },
	["line.normal.2"] = { en = "Sorry, I don't have exact change.", ru = "Сдачи нет, извините." },
	["line.normal.3"] = { en = "Cold tonight…", ru = "Холодно сегодня…" },
	["line.normal.4"] = { en = "Is this the last bus?", ru = "Это последняя маршрутка?" },
	["line.normal.5"] = { en = "Can I sit by the window?", ru = "Можно к окну?" },
	["line.normal.6"] = { en = "Next stop, please.", ru = "На следующей, пожалуйста." },
	["line.normal.7"] = { en = "Here’s my ticket.", ru = "Вот мой билет." },
	["line.normal.8"] = { en = "Please pass my fare up.", ru = "Передайте за проезд, пожалуйста." },
	["line.normal.9"] = { en = "Does this go past the hospital?", ru = "Через больницу едем?" },
	["line.normal.10"] = { en = "Finally, a warm seat.", ru = "Наконец-то в тепле." },
	["line.normal.11"] = { en = "I almost missed you.", ru = "Чуть не опоздал на маршрутку." },
	["line.normal.12"] = { en = "Sorry about the bag.", ru = "Извините за сумку." },
	["line.normal.13"] = { en = "It’s foggy by the bridge.", ru = "У моста туман." },
	["line.normal.14"] = { en = "Let me know when we get to the school.", ru = "Скажите, когда будет школа." },
	["line.normal.15"] = { en = "Is that seat free?", ru = "Место свободно?" },
	["line.normal.16"] = { en = "I’m on my way home from work.", ru = "С работы еду домой." },
	["line.normal.17"] = { en = "The window’s fogged up.", ru = "Окно запотело." },
	["line.normal.18"] = { en = "Do you have change for this?", ru = "Сдача с этой купюры найдётся?" },
	["line.normal.19"] = { en = "I’ll ride to the end of the line.", ru = "Мне до конечной." },
	["line.normal.20"] = { en = "Thanks for stopping.", ru = "Спасибо, что остановились." },
	["line.anomaly.1"] = { en = "Drop me at the stop that isn’t there.", ru = "Мне до остановки, которой нет." },
	["line.anomaly.2"] = { en = "I rode with you yesterday. And the day before.", ru = "Я ехал с вами вчера. И позавчера." },
	["line.anomaly.3"] = { en = "You can see me, right?", ru = "Вы же меня видите?" },
	["line.anomaly.4"] = { en = "Was that my stop again?", ru = "Это опять моя остановка была?" },
	["line.anomaly.5"] = { en = "The bridge used to be on the other side.", ru = "Мост раньше был с другой стороны." },
	["line.anomaly.6"] = { en = "Do you still take these coins?", ru = "Такие монеты ещё принимаете?" },
	["line.anomaly.7"] = { en = "My seat is still warm.", ru = "Моё место ещё тёплое." },
	["line.anomaly.8"] = { en = "I got off here tomorrow.", ru = "Я здесь завтра вышел." },
	["line.anomaly.9"] = { en = "Has the clock moved at all?", ru = "Часы хоть сдвинулись?" },
	["line.anomaly.10"] = { en = "I thought you’d remember me.", ru = "Думал, вы меня вспомните." },
	["line.anomaly.11"] = { en = "Keep that seat empty for me.", ru = "Оставьте мне это место пустым." },
	["line.anomaly.12"] = { en = "I can hear the depot from here.", ru = "Отсюда слышно депо." },
	["line.anomaly.13"] = { en = "It was dark before I got on, too.", ru = "До посадки тоже было темно." },
	["line.anomaly.14"] = { en = "It says thirteen on both sides.", ru = "С обеих сторон написано «тринадцать»." },
	["line.anomaly.15"] = { en = "Did the driver say my name?", ru = "Водитель назвал моё имя?" },
	["line.light.1"] = { en = "Don’t shine that in my eyes!", ru = "Не свети в глаза!" },
	["line.light.2"] = { en = "Could you point that away?", ru = "Отведи фонарь, пожалуйста." },
	["line.light.3"] = { en = "Hey, that’s bright!", ru = "Ой, как ярко!" },
	["line.light.4"] = { en = "I can’t see a thing now.", ru = "Теперь ничего не вижу." },
	["ui.close"] = { en = "Close", ru = "Закрыть" },
	["ui.cancel"] = { en = "Cancel", ru = "Отмена" },
	["settings.title"] = { en = "Settings", ru = "Настройки" },
	["settings.music"] = { en = "Music volume", ru = "Громкость музыки" },
	["settings.effects"] = { en = "Effects volume", ru = "Громкость эффектов" },
	["settings.sensitivity"] = { en = "Driver camera sensitivity", ru = "Чувствительность камеры водителя" },
	["settings.reduced"] = { en = "Reduced effects", ru = "Меньше эффектов" },
	["settings.on"] = { en = "On", ru = "Вкл." },
	["settings.off"] = { en = "Off", ru = "Выкл." },
	["settings.session_only"] = { en = "Applied for this session.", ru = "Применено на эту сессию." },
	["settings.save_failed"] = { en = "Couldn't save. Reopen settings to retry.", ru = "Не удалось сохранить. Открой настройки ещё раз." },
	["ui.you"] = { en = "{name} · you", ru = "{name} · вы" },
	["intro.title"] = { en = "MARSHRUTKA 13", ru = "МАРШРУТКА 13" },
	["intro.skip"] = { en = "Skip", ru = "Пропустить" },
	["ending.good.title"] = { en = "Shift complete", ru = "Смена окончена" },
	["ending.good.sub"] = { en = "Dawn over the depot.", ru = "Рассвет над депо." },
	["ending.bad.title"] = { en = "Route 13 never ends", ru = "Маршрут 13 не заканчивается" },
	["ending.bad.sub"] = { en = "The minibus keeps going.", ru = "Маршрутка не останавливается." },
	["lobby.title"] = { en = "Depot", ru = "Депо" },
	["lobby.ready"] = { en = "Ready", ru = "Готов" },
	["lobby.waiting"] = { en = "Waiting", ru = "Ждёт" },
	["lobby.waiting_players"] = { en = "Waiting for players", ru = "Ожидание игроков" },
	["lobby.countdown"] = { en = "Starts in {seconds}s", ru = "Старт через {seconds} с" },
	["lobby.departing"] = { en = "Departing…", ru = "Отправляемся…" },
	["lobby.countdown_started"] = { en = "Countdown started", ru = "Отсчёт начался" },
	["lobby.unready"] = { en = "Cancel readiness", ru = "Отменить готовность" },
	["tutorial.open"] = { en = "How to play", ru = "Как играть" },
	["tutorial.roles.title"] = { en = "Two jobs, one route", ru = "Две роли, один маршрут" },
	["tutorial.roles.body"] = { en = "The driver stops at marked stops and opens the doors. The conductor checks passengers and decides who can stay.", ru = "Водитель останавливается в отмеченных зонах и открывает двери. Кондуктор проверяет пассажиров и решает, кто продолжит поездку." },
	["tutorial.tools.title"] = { en = "Check the passengers", ru = "Проверяй пассажиров" },
	["tutorial.tools.body"] = { en = "Look for missing reflections in the mirror, check that tickets say Route 13 and use the flashlight when the night rules allow it.", ru = "Ищи пропавшие отражения в зеркале, сверяй номер 13 на билетах и пользуйся фонарём, если правила ночи разрешают." },
	["tutorial.eject.title"] = { en = "Eject dangerous anomalies", ru = "Высаживай опасных аномалий" },
	["tutorial.eject.body"] = { en = "Approach a dangerous passenger, choose Eject and confirm before the next stop. Leave ordinary passengers and the grandma with a bundle alone.", ru = "Подойди к опасному пассажиру, нажми «Высадить» и подтверди до следующей остановки. Обычных пассажиров и бабушку с котомкой не трогай." },
	["tutorial.night.title"] = { en = "Read the night rules", ru = "Читай правила ночи" },
	["tutorial.night.body"] = { en = "Rules change each night. Read the card before departure and check the rules sheet in the minibus when you need a reminder.", ru = "Правила меняются каждую ночь. Прочитай карточку перед рейсом и сверяйся с памяткой в салоне." },
	["tutorial.back"] = { en = "Back", ru = "Назад" },
	["dispatcher.ticket"] = { en = "Dispatch · Check a passenger’s ticket (E).", ru = "Диспетчер · Проверь билет пассажира (E)." },
	["dispatcher.light"] = { en = "Dispatch · Switch on the flashlight.", ru = "Диспетчер · Включи фонарь." },
	["dispatcher.mirror"] = { en = "Dispatch · Look in the rear-view mirror.", ru = "Диспетчер · Глянь в зеркало." },
	["dispatcher.eject"] = { en = "Dispatch · If you spot a dangerous anomaly, eject it (R).", ru = "Диспетчер · Заметишь опасную аномалию — высади (R)." },
	["dispatcher.ticket.touch"] = { en = "Dispatch · Tap Check ticket by a passenger.", ru = "Диспетчер · Нажми «Проверить билет» у пассажира." },
	["dispatcher.eject.touch"] = { en = "Dispatch · Tap Eject by a dangerous anomaly.", ru = "Диспетчер · Нажми «Высадить» у опасной аномалии." },
	["dispatcher.freeze"] = { en = "Dispatch · When the lights go out, freeze until they come back.", ru = "Диспетчер · Когда погаснет свет, замри до его возвращения." },
	["meta.open"] = { en = "Progress", ru = "Прогресс" },
	["meta.journal"] = { en = "Journal", ru = "Журнал" },
	["meta.daily"] = { en = "Daily rewards", ru = "Награды" },
	["meta.quests"] = { en = "Quests", ru = "Задания" },
	["meta.updates"] = { en = "Updates", ru = "Обновления" },
	["updates.button"] = { en = "Updates · {count}", ru = "Обновления · {count}" },
	["updates.progress.title"] = { en = "Progress at the depot", ru = "Прогресс в депо" },
	["updates.progress.body"] = { en = "Open the illustrated guide, browse your journal and check daily rewards and quests from the lobby.", ru = "В лобби можно открыть вводную с иллюстрациями, посмотреть журнал, ежедневные награды и задания." },
	["updates.winter.title"] = { en = "Winter on Route 13", ru = "Зима на маршруте 13" },
	["updates.winter.body"] = { en = "A snowy city, winter clothing for passengers and a warm glow inside the minibus.", ru = "Заснеженный город, зимняя одежда пассажиров и тёплый свет в салоне маршрутки." },
	["updates.nights.title"] = { en = "Five nights of Route 13", ru = "Пять ночей маршрута 13" },
	["updates.nights.body"] = { en = "Each night has its own rules. Reach the terminus to discover how your trip ends.", ru = "У каждой ночи свои правила. Доберись до конечной и узнай, чем закончится рейс." },
	["favorite.title"] = { en = "Favorite reward · {amount} ₸", ru = "Награда за избранное · {amount} ₸" },
	["favorite.add"] = { en = "Add to favorites", ru = "В избранное" },
	["favorite.instructions"] = { en = "Confirm the Roblox prompt to receive the one-time reward.", ru = "Подтверди добавление в избранное в Roblox, чтобы получить разовую награду." },
	["favorite.unavailable"] = { en = "The favorite reward is currently unavailable.", ru = "Награда за избранное сейчас недоступна." },
	["favorite.received"] = { en = "Reward received", ru = "Награда получена" },
	["favorite.wait"] = { en = "Wait a moment before checking again.", ru = "Подожди немного перед повторной проверкой." },
	["quests.tab.Day"] = { en = "Today", ru = "День" },
	["quests.tab.Week"] = { en = "This week", ru = "Неделя" },
	["quests.reset.Day"] = { en = "Resets at 00:00 UTC", ru = "Обновляется в 00:00 UTC" },
	["quests.reset.Week"] = { en = "Resets Mondays at 00:00 UTC", ru = "Обновляется в понедельник в 00:00 UTC" },
	["quests.goal.Wins"] = { en = "Finish trips · {count}", ru = "Заверши рейсы · {count}" },
	["quests.goal.Caught"] = { en = "Eject anomalies · {count}", ru = "Высади аномалии · {count}" },
	["quests.goal.FullRoute"] = { en = "Trips without skipping stops · {count}", ru = "Рейсы без пропуска остановок · {count}" },
	["quests.progress"] = { en = "{count} / {total}", ru = "{count} / {total}" },
	["quests.reward"] = { en = "Reward {amount} ₸", ru = "Награда {amount} ₸" },
	["quests.paid"] = { en = "Received +{amount} ₸", ru = "Получено +{amount} ₸" },
	["daily.today"] = { en = "Day {step} received · +{amount} ₸", ru = "День {step} получен · +{amount} ₸" },
	["daily.day"] = { en = "Day {day} · {amount} ₸", ru = "День {day} · {amount} ₸" },
	["daily.received"] = { en = "Received", ru = "Получено" },
	["daily.current"] = { en = "Today", ru = "Сегодня" },
	["daily.upcoming"] = { en = "Upcoming", ru = "Впереди" },
	["daily.reset"] = { en = "A day starts at 00:00 UTC. Miss a day and the streak starts over.", ru = "День начинается в 00:00 UTC. После пропуска серия начнётся заново." },
	["meta.loading"] = { en = "Loading profile…", ru = "Загружаем профиль…" },
	["meta.profile_unavailable"] = { en = "Profile unavailable. Close and try again.", ru = "Профиль недоступен. Закрой окно и попробуй ещё раз." },
	["journal.tab.Anomalies"] = { en = "Anomalies", ru = "Аномалии" },
	["journal.tab.Events"] = { en = "Events", ru = "События" },
	["journal.tab.Endings"] = { en = "Endings", ru = "Концовки" },
	["journal.locked"] = { en = "Undiscovered", ru = "Не открыто" },
	["journal.progress"] = { en = "Discovered {count} of {total}", ru = "Открыто {count} из {total}" },
	["journal.Events.WindowKnock.name"] = { en = "Window knock", ru = "Стук в окно" },
	["journal.Events.WindowKnock.hint"] = { en = "Something tapped on the glass from outside.", ru = "Кто-то постучал по стеклу снаружи." },
	["journal.Events.RoofBang.name"] = { en = "Bang on the roof", ru = "Удар по крыше" },
	["journal.Events.RoofBang.hint"] = { en = "A heavy thud broke the quiet above the aisle.", ru = "Над проходом раздался тяжёлый удар." },
	["journal.Events.FigureOnRoad.name"] = { en = "Figure on the road", ru = "Фигура на дороге" },
	["journal.Events.FigureOnRoad.hint"] = { en = "A figure appeared ahead in the headlights.", ru = "В свете фар показалась фигура." },
	["journal.Events.PhoneRing.name"] = { en = "Ringing phone", ru = "Звонок телефона" },
	["journal.Events.PhoneRing.hint"] = { en = "A phone rang from a seat where no one answered.", ru = "Телефон звонил на сиденье, но никто не ответил." },
	["journal.Events.Stare.name"] = { en = "The stare", ru = "Пристальный взгляд" },
	["journal.Events.Stare.hint"] = { en = "For several seconds, a passenger never looked away.", ru = "Несколько секунд пассажир смотрел не отрываясь." },
	["journal.Events.BackSeatFigure.name"] = { en = "In the back seat", ru = "На заднем сиденье" },
	["journal.Events.BackSeatFigure.hint"] = { en = "A silhouette appeared when the lights went out.", ru = "Когда погас свет, в конце салона появился силуэт." },
	["journal.Events.Jumpscare.name"] = { en = "End of the run", ru = "Конец рейса" },
	["journal.Events.Jumpscare.hint"] = { en = "Something reached the crew before the minibus reached the terminus.", ru = "Кто-то добрался до экипажа раньше, чем маршрутка до конечной." },
	["journal.Events.Breakdown.name"] = { en = "Engine failure", ru = "Заглохший мотор" },
	["journal.Events.Breakdown.hint"] = { en = "The engine stopped on the route.", ru = "На маршруте заглох мотор." },
	["journal.Events.FakeStop.name"] = { en = "The false stop", ru = "Ложная остановка" },
	["journal.Events.FakeStop.hint"] = { en = "A stop appeared where the route has none.", ru = "Посреди маршрута появилась незапланированная остановка." },
	["journal.Endings.Good.name"] = { en = "The last stop", ru = "Последняя остановка" },
	["journal.Endings.Good.hint"] = { en = "The crew completed the last night with at least two stars.", ru = "Экипаж завершил последнюю ночь с двумя звёздами или больше." },
	["journal.Endings.Bad.name"] = { en = "Route 13 never ends", ru = "Маршрут 13 не заканчивается" },
	["journal.Endings.Bad.hint"] = { en = "The crew reached the terminus on the last night and found themselves back at the depot.", ru = "На последней ночи экипаж доехал до конечной и снова оказался в депо." },
	["tutorial.next"] = { en = "Next", ru = "Далее" },
	["tutorial.done"] = { en = "Done", ru = "Готово" },
	["driver.throttle"] = { en = "Gas", ru = "Газ" },
	["driver.brake"] = { en = "Brake", ru = "Тормоз" },
	["driver.horn"] = { en = "Horn", ru = "Сигнал" },
	["driver.doors"] = { en = "Doors", ru = "Двери" },
	["breakdown.title"] = { en = "Engine stalled", ru = "Мотор заглох" },
	["breakdown.time_left"] = { en = "{seconds}s", ru = "{seconds} с" },
	["breakdown.hint"] = { en = "Hold Restart at the back of the minibus.", ru = "Удерживай «Завести» у двигателя в хвосте." },
	["breakdown.restart"] = { en = "Restart", ru = "Завести" },
	["hud.guide"] = { en = "Conductor's Guide", ru = "Памятка кондуктора" },
	["rules.title"] = { en = "Minibus Rules", ru = "Правила маршрутки" },
	["night.card"] = { en = "NIGHT {number} · {name}", ru = "НОЧЬ {number} · {name}" },
	["night.choose"] = { en = "Choose night", ru = "Выбрать ночь" },
	["night.leader"] = { en = "Leader · {name}", ru = "Лидер · {name}" },
	["night.no_leader"] = { en = "The first ready player leads", ru = "Лидер — первый готовый игрок" },
	["night.locked"] = { en = "Locked", ru = "Закрыта" },
	["night.selected"] = { en = "Selected", ru = "Выбрана" },
	["night.unlocked"] = { en = "Night {number} unlocked!", ru = "Ночь {number} открыта!" },
	["ghost.title"] = { en = "You are a ghost", ru = "Ты призрак" },
	["ghost.knock"] = { en = "Knock", ru = "Постучать" },
	["ghost.flicker"] = { en = "Flicker lights", ru = "Мигнуть светом" },
	["ghost.return"] = { en = "Return", ru = "Вернуться" },
	["ghost.buy_return"] = { en = "Buy a return", ru = "Купить возвращение" },
	["ghost.return_unavailable"] = { en = "Return unavailable", ru = "Возвращение недоступно" },
	["ghost.no_target"] = { en = "Look at a passenger", ru = "Посмотри на пассажира" },
	["night.1.name"] = { en = "First Trip", ru = "Первый рейс" },
	["night.2.name"] = { en = "Fog", ru = "Туман" },
	["night.3.name"] = { en = "Grandma", ru = "Бабушка" },
	["night.4.name"] = { en = "Keep the Light Off", ru = "Не свети" },
	["night.5.name"] = { en = "Terminus", ru = "Конечная" },
	["rule.eject_anomalies"] = { en = "Eject dangerous passengers before the next stop.", ru = "Высаживай опасных пассажиров до следующей остановки." },
	["rule.check_tickets"] = { en = "Check for route No. 13 and the current year.", ru = "Проверь маршрут №13 и текущий год в билете." },
	["rule.controller"] = { en = "Clear the bus of anomalies before the inspector checks it.", ru = "Очисти салон от аномалий до проверки контролёра." },
	["rule.grandma"] = { en = "Leave the grandma with a bundle alone.", ru = "Бабушку с котомкой не трогай." },
	["rule.coins"] = { en = "Check the fare for strange coins.", ru = "Проверяй сдачу на странные монеты." },
	["rule.standing"] = { en = "Keep your light off anyone standing with their back to you.", ru = "Не свети на того, кто стоит к тебе спиной." },
	["rule.blackout_freeze"] = { en = "Freeze when the lights go out.", ru = "Замри, когда погаснет свет." },
	["rule.keep_lights"] = { en = "If the lights go out, hold the Shadow back with your flashlight and flip the switch by the driver.", ru = "Если свет погас, держи Тень лучом фонаря и включи рубильник у водителя." },
	["rule.fake_stop"] = { en = "Keep the doors shut at stops with blank signs.", ru = "Не открывай двери у остановок без названия." },
	["shadow.fuse"] = { en = "Restore lights", ru = "Рубильник" },
	["rule.no_unscheduled_stops"] = { en = "Never stop between stops, even if someone asks.", ru = "Не тормози между остановками, даже если просят." },
	["rule.real_controller"] = { en = "The real inspector wears blue and carries a badge.", ru = "Настоящий контролёр — в синей форме с жетоном." },
	["hud.driver"] = { en = "Driver", ru = "Водитель" },
	["hud.conductor"] = { en = "Conductor", ru = "Кондуктор" },
	["hud.role_pending"] = { en = "Role —", ru = "Роль —" },
	["hud.stop"] = { en = "Stop {index}/{total} · {name}", ru = "Остановка {index}/{total} · {name}" },
	["hud.stop_pending"] = { en = "Stop —/{total}", ru = "Остановка —/{total}" },
	["hud.stop_announcement"] = { en = "Next stop: {name}", ru = "Следующая остановка: {name}" },
	["hud.stop_distance"] = { en = "To the stop: {meters} m", ru = "До остановки: {meters} м" },
	["hud.open_doors"] = { en = "Open the doors", ru = "Открывай двери" },
	["hud.health"] = { en = "Health {value}/{max}", ru = "Прочность {value}/{max}" },
	["hud.health_pending"] = { en = "Health —", ru = "Прочность —" },
	["conductor.passenger"] = { en = "Passenger", ru = "Пассажир" },
	["conductor.mirror"] = { en = "Mirror", ru = "Зеркало" },
	["conductor.rearview"] = { en = "Rear-view mirror", ru = "Зеркало заднего вида" },
	["conductor.cabin_unavailable"] = { en = "Cabin view unavailable", ru = "Салон пока недоступен" },
	["conductor.eject"] = { en = "Eject", ru = "Высадить" },
	["conductor.flashlight"] = { en = "Flashlight · {seconds}s", ru = "Фонарь · {seconds} с" },
	["conductor.ticket"] = { en = "TICKET", ru = "БИЛЕТ" },
	["conductor.ticket_details"] = { en = "Route {route}\nDate {date}", ru = "Маршрут {route}\nДата {date}" },
	["fare.pass"] = { en = "Pass the fare, please", ru = "Передайте за проезд" },
	["coin.tenge_100"] = { en = "100 tenge", ru = "100 тенге" },
	["coin.kopeck_1961"] = { en = "Kopeck · 1961", ru = "Копейка · 1961" },
	["coin.blank"] = { en = "Unmarked coin", ru = "Монета без надписей" },
	["conductor.eject_title"] = { en = "Eject passenger", ru = "Высадка пассажира" },
	["conductor.eject_confirm"] = { en = "Eject this passenger?", ru = "Точно высадить?" },
	["conductor.inspect"] = { en = "Check ticket", ru = "Проверить билет" },
	["shop.title"] = { en = "Shop", ru = "Магазин" },
	["cosmetics.tab"] = { en = "Cosmetics", ru = "Косметика" },
	["cosmetics.flashlights"] = { en = "Flashlight skins", ru = "Скины фонаря" },
	["cosmetics.effects"] = { en = "Taken effects", ru = "Эффекты «забрали»" },
	["cosmetics.equip"] = { en = "Equip", ru = "Надеть" },
	["cosmetics.equipped"] = { en = "Equipped", ru = "Выбрано" },
	["cosmetics.profile_unavailable"] = { en = "Profile is loading.", ru = "Профиль загружается." },
	["cosmetics.insufficient"] = { en = "Not enough tenge.", ru = "Не хватает тенге." },
	["cosmetics.price"] = { en = "Buy · {price} ₸", ru = "Купить · {price} ₸" },
	["cosmetics.robux"] = { en = "Buy with Robux", ru = "Купить за Robux" },
	["cosmetics.Classic"] = { en = "Classic", ru = "Классика" },
	["cosmetics.Warm"] = { en = "Warm", ru = "Тёплый свет" },
	["cosmetics.Neon"] = { en = "Neon", ru = "Неон" },
	["cosmetics.Alarm"] = { en = "Alarm", ru = "Тревога" },
	["cosmetics.Rainbow"] = { en = "Rainbow", ru = "Радуга" },
	["cosmetics.Fade"] = { en = "Fade", ru = "Растворение" },
	["cosmetics.Hands"] = { en = "Hands Below", ru = "Руки из-под пола" },
	["cosmetics.Ash"] = { en = "Ash", ru = "Пепел" },
	["cosmetics.Ceiling"] = { en = "Ceiling", ru = "Потолок" },
	["shop.vip"] = { en = "VIP Minibus", ru = "VIP-маршрутка" },
	["shop.vip_benefit"] = { en = "Skin and 2× tenge", ru = "Скин и ×2 тенге" },
	["shop.radio"] = { en = "Radio", ru = "Радио" },
	["shop.radio_benefit"] = { en = "Music in the cabin", ru = "Музыка в салоне" },
	["shop.amulet"] = { en = "Amulet", ru = "Оберег" },
	["shop.amulet_benefit"] = { en = "Saves the bus, +{health} health", ru = "Спасает автобус, +{health} прочности" },
	["shop.unavailable"] = { en = "Unavailable", ru = "Недоступно" },
	["shop.turn_off"] = { en = "Turn off", ru = "Выключить" },
	["shop.turn_on"] = { en = "Turn on", ru = "Включить" },
	["shop.owned"] = { en = "Owned", ru = "Куплено" },
	["shop.purchasing"] = { en = "Purchasing…", ru = "Покупка…" },
	["shop.buy"] = { en = "Buy", ru = "Купить" },
	["shop.music_missing"] = { en = "Radio music is not configured yet.", ru = "Музыка для радио ещё не настроена." },
	["shop.radio_unavailable"] = { en = "Radio is currently unavailable.", ru = "Радио сейчас недоступно." },
	["shop.purchase_failed"] = { en = "Could not open the purchase prompt.", ru = "Не удалось открыть покупку." },
	["results.earnings"] = { en = "Trip earnings", ru = "За рейс" },
	["results.caught"] = { en = "Anomalies", ru = "Аномалии" },
	["results.mistakes"] = { en = "Mistakes", ru = "Ошибки" },
	["results.stops"] = { en = "Stops", ru = "Остановки" },
	["results.depot"] = { en = "Back to depot", ru = "В депо" },
	["results.win"] = { en = "Victory", ru = "Победа" },
	["results.loss"] = { en = "Defeat", ru = "Поражение" },
	["results.preview"] = { en = "Preview results", ru = "Пример итогов" },
	["results.preview_toast"] = { en = "Preview toast", ru = "Пример тоста" },
	["notify.next_stop"] = { en = "Next stop", ru = "Следующая остановка" },
	["notify.doors_open"] = { en = "The doors are still open.", ru = "Двери ещё открыты" },
	["notify.anomaly_ejected"] = { en = "Ejected: {anomaly} · +{reward} ₸", ru = "Высажена аномалия «{anomaly}» · +{reward} ₸" },
	["feedback.ejected"] = { en = "ANOMALY EJECTED", ru = "АНОМАЛИЯ ВЫСАЖЕНА" },
	["feedback.discovery"] = { en = "NEW ANOMALY IN THE JOURNAL +{reward} ₸", ru = "НОВАЯ АНОМАЛИЯ В ЖУРНАЛЕ +{reward} ₸" },
	["feedback.skipped"] = { en = "STOP SKIPPED", ru = "ОСТАНОВКА ПРОПУЩЕНА" },
	["results.quests.Day"] = { en = "Today · trips {Wins} · ejections {Caught} · full routes {FullRoute}", ru = "День · рейсы {Wins} · высадки {Caught} · без пропусков {FullRoute}" },
	["results.quests.Week"] = { en = "Week · trips {Wins} · ejections {Caught} · full routes {FullRoute}", ru = "Неделя · рейсы {Wins} · высадки {Caught} · без пропусков {FullRoute}" },
	["results.badges"] = { en = "Badges · {names}", ru = "Бейджи · {names}" },
	["results.no_badges"] = { en = "No new badges", ru = "Новых бейджей нет" },
	["results.badge.night"] = { en = "Night {number}", ru = "Ночь {number}" },
	["results.badge.PerfectNight"] = { en = "Perfect night", ru = "Идеальная ночь" },
	["results.badge.EndingGood"] = { en = "The last stop", ru = "Последняя остановка" },
	["results.badge.EndingBad"] = { en = "Route 13 never ends", ru = "Маршрут 13 не заканчивается" },
	["notify.human_ejected"] = { en = "That passenger was human · −{penalty} ₸", ru = "Пассажир был человеком · −{penalty} ₸" },
	["notify.amulet_saved"] = { en = "{player}'s amulet saved the bus!", ru = "Оберег игрока {player} спас автобус!" },
	["toast.anomaly_ejected"] = { en = "Anomaly ejected.", ru = "Аномалия высажена" },
	["toast.human_ejected"] = { en = "That passenger was human.", ru = "Пассажир был человеком" },
	["toast.amulet_saved"] = { en = "An amulet saved the bus!", ru = "Оберег спас автобус!" },
	["notify.trip_finished"] = { en = "Last stop! The trip is over.", ru = "Конечная! Рейс окончен" },
	["notify.returned_to_bus"] = { en = "You fell behind and were returned to the cabin.", ru = "Ты отстал от маршрутки — вернули в салон" },
	["notify.balance_unavailable"] = { en = "Your balance is temporarily unavailable.", ru = "Баланс временно недоступен." },
	["notify.balance_restored"] = { en = "Your balance is available again.", ru = "Баланс снова доступен." },
	["notify.amulet_added"] = { en = "Amulet added.", ru = "Оберег добавлен." },
	["notify.safe_ejected"] = { en = "They were on our side · −{penalty} ₸", ru = "Это был свой пассажир · −{penalty} ₸" },
	["notify.stop_request"] = { en = "“Stop here, please!”", ru = "«Остановите здесь, пожалуйста!»" },
	["notify.stop_skipped"] = { en = "Passed “{stop}” without opening the doors.", ru = "Проехали остановку «{stop}» без открытия дверей." },
	["notify.controller_boarded"] = { en = "The inspector is on board.", ru = "В салон вошёл контролёр." },
	["notify.controller_clean"] = { en = "Inspection passed · +{bonus} ₸", ru = "Проверка пройдена · +{bonus} ₸" },
	["notify.controller_found"] = { en = "The inspector found {count} anomalies.", ru = "Контролёр нашёл аномалии: {count}." },
	["notify.player_taken"] = { en = "{player} was taken.", ru = "Забрали игрока {player}." },
	["notify.late_runner_missed"] = { en = "You left a passenger behind. −{penalty} ₸", ru = "Эх, не подождали… −{penalty} ₸" },
	["notify.breakdown"] = { en = "The engine stalled. Restart it at the back.", ru = "Мотор заглох. Заведи его в хвосте." },
	["notify.breakdown_fixed"] = { en = "The engine is running again.", ru = "Мотор снова работает." },
	["notify.breakdown_taken"] = { en = "{player} was taken during the breakdown.", ru = "Во время поломки забрали игрока {player}." },
	["notify.shadow"] = { en = "The lights went out. Hold the Shadow back and find the switch by the driver.", ru = "Свет погас. Держи Тень лучом и найди рубильник у водителя." },
	["notify.lights_restored"] = { en = "The lights are back.", ru = "Свет вернулся." },
	["notify.fake_stop_opened"] = { en = "You opened the doors at a stop with a blank sign.", ru = "Ты открыл двери у остановки без названия." },
	["notify.player_revived"] = { en = "{player} returned to the bus.", ru = "Игрок {player} вернулся в салон." },
	["notify.freeze"] = { en = "The lights are out. Freeze!", ru = "Свет погас. Замри!" },
	["stop.sign"] = { en = "{index}. {name}", ru = "{index}. {name}" },
	["stop.1"] = { en = "Market", ru = "Рынок" },
	["stop.2"] = { en = "Hospital", ru = "Больница" },
	["stop.3"] = { en = "School No. 13", ru = "Школа №13" },
	["stop.4"] = { en = "Old Bridge", ru = "Старый мост" },
	["stop.5"] = { en = "Factory", ru = "Завод" },
	["stop.6"] = { en = "Cemetery", ru = "Кладбище" },
	["stop.7"] = { en = "Substation", ru = "Подстанция" },
	["stop.8"] = { en = "Terminus", ru = "Конечная" },
	["anomaly.NoReflection.name"] = { en = "No reflection", ru = "Без отражения" },
	["anomaly.NoReflection.hint"] = { en = "Look in the mirror. Is anyone missing?", ru = "Посмотри в зеркало: кого-то из пассажиров в нём нет?" },
	["anomaly.WrongTicket.name"] = { en = "A ticket from 1986", ru = "Билет из 1986-го" },
	["anomaly.WrongTicket.hint"] = { en = "Check the tickets for route No. 13 and the current year.", ru = "Проверь билеты: маршрут должен быть №13, а год — нынешний." },
	["anomaly.NoShadow.name"] = { en = "Ghost", ru = "Призрак" },
	["anomaly.NoShadow.hint"] = { en = "Shine your flashlight on them. Some passengers turn see-through.", ru = "Посвети фонариком: сквозь некоторых пассажиров просвечивает." },
	["anomaly.GlowingEyes.name"] = { en = "Glowing eyes", ru = "Светящиеся глаза" },
	["anomaly.GlowingEyes.hint"] = { en = "If their eyes glow in the flashlight beam, look closer.", ru = "В темноте фонарик отражается в глазах только у… них." },
	["anomaly.Twin.name"] = { en = "Double", ru = "Двойник" },
	["anomaly.Twin.hint"] = { en = "Two identical passengers? One of them doesn't belong.", ru = "Два одинаковых пассажира? Один из них лишний." },
	["anomaly.WrongHead.name"] = { en = "Head turned backwards", ru = "Голова задом наперёд" },
	["anomaly.WrongHead.hint"] = { en = "Look closely at which way each passenger is facing.", ru = "Присмотрись, куда смотрят пассажиры. Все ли смотрят вперёд?" },
	["anomaly.StrangeCoin.name"] = { en = "Strange Coin", ru = "Странная монета" },
	["anomaly.StrangeCoin.hint"] = { en = "Fares are paid in tenge. Watch for kopecks or blank coins.", ru = "Платят только тенге. Копейки и монеты без надписей — не наши." },
	["anomaly.Grandma.name"] = { en = "Grandma with a Bundle", ru = "Бабушка с котомкой" },
	["anomaly.Grandma.hint"] = { en = "Leave the grandma in a headscarf with a bundle alone. She's on our side.", ru = "Бабушку в платке с котомкой не трогай. Она странная, но своя." },
	["anomaly.Standing.name"] = { en = "Facing Away", ru = "Стоящий спиной" },
	["anomaly.Standing.hint"] = { en = "Never shine your flashlight at someone standing with their back to you.", ru = "Если пассажир стоит в проходе спиной к тебе, не свети на него фонарём." },
	["anomaly.StopRequest.name"] = { en = "“Stop Here!”", ru = "«Остановите здесь!»" },
	["anomaly.StopRequest.hint"] = { en = "Never stop between stops, no matter who asks.", ru = "Не останавливайся между остановками, кто бы ни просил." },
	["anomaly.FakeController.name"] = { en = "Fake Inspector", ru = "Фальшивый контролёр" },
	["anomaly.FakeController.hint"] = { en = "The real inspector wears blue and carries a badge. Eject impostors.", ru = "Настоящий контролёр в синей форме с жетоном. Самозванца высаживай." },
}

local locale = LocalizationService.RobloxLocaleId
if RunService:IsStudio() then
	local previewLocale = Workspace:GetAttribute("StudioLocale")
	if type(previewLocale) == "string" then
		locale = previewLocale
	end
end
local isRussian = string.match(string.lower(locale), "^([a-z]+)") == "ru"

local Strings = {}

function Strings.get(key: string, parameters: Parameters?): string
	local entry = catalog[key]
	if not entry then
		return key
	end
	local translated = if isRussian then entry.ru else entry.en
	if type(parameters) ~= "table" then
		return translated
	end
	local formatted = string.gsub(translated, "{([%w_]+)}", function(name)
		local value = parameters[name]
		local kind = type(value)
		return if kind == "string" or kind == "number" or kind == "boolean" then tostring(value) else "{" .. name .. "}"
	end)
	return formatted
end

function Strings.stopName(index: number, fallback: string?): string
	local entry = catalog[`stop.{index}`]
	if not entry then
		return fallback or tostring(index)
	end
	if fallback and fallback ~= "" and fallback ~= entry.ru and fallback ~= entry.en then
		return fallback
	end
	return if isRussian then entry.ru else entry.en
end

function Strings.notify(key: string, parameters: Parameters?): string
	if string.sub(key, 1, 7) ~= "notify." then
		return key
	end
	local params: Parameters = if type(parameters) == "table" then parameters else {}
	if key == "notify.anomaly_ejected" then
		local anomalyId, reward = params.anomalyId, params.reward
		if type(anomalyId) == "string" and type(reward) == "number" then
			local nameKey = `anomaly.{anomalyId}.name`
			if catalog[nameKey] then
				return Strings.get(key, { anomaly = Strings.get(nameKey), reward = reward })
			end
		end
		return Strings.get("toast.anomaly_ejected")
	elseif key == "notify.human_ejected" then
		local penalty = params.penalty
		return if type(penalty) == "number"
			then Strings.get(key, { penalty = math.abs(penalty) })
			else Strings.get("toast.human_ejected")
	elseif key == "notify.amulet_saved" then
		local player = params.player
		return if type(player) == "string" and player ~= ""
			then Strings.get(key, { player = player })
			else Strings.get("toast.amulet_saved")
	elseif key == "notify.stop_skipped" and type(params.stop) == "number" then
		return Strings.get(key, { stop = Strings.stopName(params.stop) })
	end
	return Strings.get(key, params)
end

return table.freeze(Strings)
