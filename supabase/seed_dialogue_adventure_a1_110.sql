-- Adds 110 new, active A1 mini-dialogues to the existing bigint-ID catalog.
-- Run after 20261025000000_dialogue_adventure_schema.sql in Supabase SQL Editor.
-- The seed is repeatable: stable content_key/scenario IDs are upserted and
-- their child lines and quiz questions are replaced from this canonical seed.

BEGIN;

-- Keep a translated dialogue title even on the older title/category schema.
ALTER TABLE public.dialogues ADD COLUMN IF NOT EXISTS title_tr text;

CREATE TEMP TABLE a1_seed (
  content_key text PRIMARY KEY,
  location_id text NOT NULL,
  location_tr text NOT NULL,
  location_en text NOT NULL,
  location_icon text NOT NULL,
  title_en text NOT NULL,
  title_tr text NOT NULL,
  objective_en text NOT NULL,
  objective_tr text NOT NULL,
  ask_en text NOT NULL,
  ask_tr text NOT NULL,
  answer_en text NOT NULL,
  answer_tr text NOT NULL
) ON COMMIT DROP;

INSERT INTO a1_seed VALUES
-- CAFE: 10 scenes
('a1_100_cafe_coffee','cafe','Kafe','Cafe','local_cafe','Order a Coffee','Kahve siparişi ver','Order a small coffee.','Küçük bir kahve sipariş et.','Hi. Can I have a small coffee, please?','Merhaba. Küçük bir kahve alabilir miyim, lütfen?','Of course. Would you like milk?','Elbette. Süt ister misiniz?'),
('a1_100_cafe_table','cafe','Kafe','Cafe','local_cafe','Ask for a Table','Masa iste','Ask for a table for two.','İki kişilik masa iste.','Do you have a table for two?','İki kişilik masanız var mı?','Yes. This table is free.','Evet. Bu masa boş.'),
('a1_100_cafe_menu','cafe','Kafe','Cafe','local_cafe','Ask for the Menu','Menüyü iste','Ask to see the menu.','Menüyü görmek iste.','Can I see the menu, please?','Menüyü görebilir miyim, lütfen?','Yes. Here you are.','Tabii. Buyurun.'),
('a1_100_cafe_tea','cafe','Kafe','Cafe','local_cafe','Order Tea','Çay siparişi ver','Order a cup of tea.','Bir fincan çay sipariş et.','I would like a cup of tea, please.','Bir fincan çay istiyorum, lütfen.','Sure. Black tea or green tea?','Tabii. Siyah çay mı yeşil çay mı?'),
('a1_100_cafe_cake','cafe','Kafe','Cafe','local_cafe','Choose a Cake','Kek seç','Choose a piece of cake.','Bir dilim kek seç.','Can I have the chocolate cake?','Çikolatalı kek alabilir miyim?','Yes. One piece of chocolate cake.','Evet. Bir dilim çikolatalı kek.'),
('a1_100_cafe_water','cafe','Kafe','Cafe','local_cafe','Ask for Water','Su iste','Ask for a glass of water.','Bir bardak su iste.','Can I have some water, please?','Biraz su alabilir miyim, lütfen?','Of course. Here is a glass of water.','Elbette. Bir bardak su.'),
('a1_100_cafe_wifi','cafe','Kafe','Cafe','local_cafe','Ask for Wi-Fi','Wi-Fi şifresini sor','Ask for the Wi-Fi password.','Wi-Fi şifresini sor.','Is there Wi-Fi here?','Burada Wi-Fi var mı?','Yes. The password is on the menu.','Evet. Şifre menüde yazıyor.'),
('a1_100_cafe_bill','cafe','Kafe','Cafe','local_cafe','Ask for the Bill','Hesabı iste','Ask to pay the bill.','Hesabı ödemek iste.','Can I have the bill, please?','Hesabı alabilir miyim, lütfen?','Of course. It is ten pounds.','Elbette. On pound.'),
('a1_100_cafe_takeaway','cafe','Kafe','Cafe','local_cafe','Take Coffee Away','Kahveyi paket al','Order coffee to take away.','Paket kahve sipariş et.','A coffee to go, please.','Paket bir kahve, lütfen.','Small or large?','Küçük mü büyük mü?'),
('a1_100_cafe_sugar','cafe','Kafe','Cafe','local_cafe','Ask for Sugar','Şeker iste','Ask for sugar with your tea.','Çayın için şeker iste.','Can I have some sugar, please?','Biraz şeker alabilir miyim, lütfen?','Yes. It is on the table.','Evet. Masanın üzerinde.'),
-- HOTEL: 10 scenes
('a1_100_hotel_checkin','hotel','Otel','Hotel','hotel','Check In','Otele giriş yap','Check in and give your name.','Giriş yap ve adını söyle.','Hello. I have a room. My name is Anna Lee.','Merhaba. Bir odam var. Adım Anna Lee.','Welcome, Ms Lee. Can I see your passport?','Hoş geldiniz Bayan Lee. Pasaportunuzu görebilir miyim?'),
('a1_100_hotel_key','hotel','Otel','Hotel','hotel','Get the Room Key','Oda anahtarını al','Ask for your room key.','Oda anahtarını iste.','Can I have my room key, please?','Oda anahtarımı alabilir miyim, lütfen?','Yes. Your room is number twelve.','Evet. Odanız on iki numara.'),
('a1_100_hotel_breakfast','hotel','Otel','Hotel','hotel','Ask About Breakfast','Kahvaltıyı sor','Ask when breakfast starts.','Kahvaltının ne zaman başladığını sor.','What time is breakfast?','Kahvaltı saat kaçta?','It is from seven to ten.','Yediden ona kadar.'),
('a1_100_hotel_wifi','hotel','Otel','Hotel','hotel','Hotel Wi-Fi','Otel Wi-Fi bilgisi al','Ask for the hotel Wi-Fi password.','Otelin Wi-Fi şifresini sor.','What is the Wi-Fi password?','Wi-Fi şifresi nedir?','It is hotel2026.','hotel2026.'),
('a1_100_hotel_towels','hotel','Otel','Hotel','hotel','Ask for Towels','Havlu iste','Ask for two clean towels.','İki temiz havlu iste.','Can I have two towels, please?','İki havlu alabilir miyim, lütfen?','Certainly. We will bring them now.','Tabii. Şimdi getireceğiz.'),
('a1_100_hotel_latecheckout','hotel','Otel','Hotel','hotel','Late Check-Out','Geç çıkış iste','Ask to leave the room later.','Odadan daha geç çıkmayı iste.','Can I leave at one o’clock?','Saat birde çıkabilir miyim?','Yes, that is fine.','Evet, uygun.'),
('a1_100_hotel_luggage','hotel','Otel','Hotel','hotel','Leave Your Bags','Çantaları bırak','Ask to leave your bags at reception.','Çantalarını resepsiyonda bırakmayı sor.','Can I leave my bags here?','Çantalarımı burada bırakabilir miyim?','Yes. We can keep them for you.','Evet. Sizin için saklayabiliriz.'),
('a1_100_hotel_elevator','hotel','Otel','Hotel','hotel','Find the Lift','Asansörü bul','Ask where the lift is.','Asansörün nerede olduğunu sor.','Where is the lift, please?','Asansör nerede, lütfen?','It is next to the stairs.','Merdivenlerin yanında.'),
('a1_100_hotel_problem','hotel','Otel','Hotel','hotel','Report a Room Problem','Oda sorununu bildir','Tell reception the room is cold.','Resepsiyona odanın soğuk olduğunu söyle.','My room is very cold.','Odam çok soğuk.','I am sorry. I will check the heater.','Üzgünüm. Isıtıcıyı kontrol edeceğim.'),
('a1_100_hotel_checkout','hotel','Otel','Hotel','hotel','Check Out','Otelden çıkış yap','Check out and return the key.','Çıkış yap ve anahtarı ver.','I am ready to check out. Here is my key.','Çıkış yapmaya hazırım. Anahtarım burada.','Thank you. Did you enjoy your stay?','Teşekkürler. Konaklamanız güzel geçti mi?'),
-- SUPERMARKET: 10 scenes
('a1_100_market_apples','supermarket','Market','Supermarket','shopping_cart','Buy Apples','Elma al','Ask for a kilo of apples.','Bir kilo elma iste.','Can I have a kilo of apples, please?','Bir kilo elma alabilir miyim, lütfen?','Of course. Red or green apples?','Elbette. Kırmızı mı yeşil elma mı?'),
('a1_100_market_milk','supermarket','Market','Supermarket','shopping_cart','Find the Milk','Sütün yerini sor','Ask where the milk is.','Sütün nerede olduğunu sor.','Excuse me. Where is the milk?','Affedersiniz. Süt nerede?','It is in the fridge at the back.','Arkadaki buzdolabında.'),
('a1_100_market_bread','supermarket','Market','Supermarket','shopping_cart','Buy Bread','Ekmek al','Ask for a loaf of bread.','Bir somun ekmek iste.','I need one loaf of bread, please.','Bir somun ekmeğe ihtiyacım var, lütfen.','Here you are.','Buyurun.'),
('a1_100_market_basket','supermarket','Market','Supermarket','shopping_cart','Get a Basket','Sepet al','Ask for a shopping basket.','Alışveriş sepeti iste.','Where can I get a basket?','Nereden sepet alabilirim?','You can take one by the door.','Kapının yanından bir tane alabilirsiniz.'),
('a1_100_market_price','supermarket','Market','Supermarket','shopping_cart','Ask the Price','Fiyatı sor','Ask how much the bananas cost.','Muzların fiyatını sor.','How much are these bananas?','Bu muzlar ne kadar?','They are two pounds a kilo.','Kilosu iki pound.'),
('a1_100_market_card','supermarket','Market','Supermarket','shopping_cart','Pay by Card','Kartla öde','Pay for your shopping by card.','Alışverişini kartla öde.','Can I pay by card?','Kartla ödeyebilir miyim?','Yes. Please tap your card here.','Evet. Kartınızı buraya dokundurun.'),
('a1_100_market_bag','supermarket','Market','Supermarket','shopping_cart','Ask for a Bag','Poşet iste','Ask for a shopping bag.','Alışveriş poşeti iste.','Can I have a bag, please?','Bir poşet alabilir miyim, lütfen?','Yes. It is ten pence.','Evet. On peni.'),
('a1_100_market_eggs','supermarket','Market','Supermarket','shopping_cart','Buy Eggs','Yumurta al','Ask for six eggs.','Altı yumurta iste.','Do you have a box of six eggs?','Altılı yumurta kutunuz var mı?','Yes, here is one.','Evet, buyurun.'),
('a1_100_market_queue','supermarket','Market','Supermarket','shopping_cart','Find the Queue','Kasayı bul','Ask where to pay.','Ödemeyi nerede yapacağını sor.','Where is the checkout?','Kasa nerede?','It is at the front of the shop.','Mağazanın ön tarafında.'),
('a1_100_market_receipt','supermarket','Market','Supermarket','shopping_cart','Get a Receipt','Fiş al','Ask for your receipt.','Fişini iste.','Can I have my receipt, please?','Fişimi alabilir miyim, lütfen?','Of course. Here it is.','Elbette. Buyurun.'),
-- RESTAURANT: 10 scenes
('a1_100_restaurant_table','restaurant','Restoran','Restaurant','restaurant','Book a Table','Masa ayırt','Ask for a table for three.','Üç kişilik masa iste.','A table for three, please.','Üç kişilik bir masa, lütfen.','Certainly. Please follow me.','Elbette. Lütfen beni takip edin.'),
('a1_100_restaurant_soup','restaurant','Restoran','Restaurant','restaurant','Order Soup','Çorba sipariş et','Order the tomato soup.','Domates çorbası sipariş et.','I would like the tomato soup, please.','Domates çorbası istiyorum, lütfen.','Would you like bread with it?','Yanında ekmek ister misiniz?'),
('a1_100_restaurant_vegetarian','restaurant','Restoran','Restaurant','restaurant','Ask for a Vegetarian Meal','Vejetaryen yemek sor','Ask for a meal without meat.','Etsiz bir yemek sor.','Do you have a meal without meat?','Etsiz bir yemeğiniz var mı?','Yes. The vegetable pasta is good.','Evet. Sebzeli makarna güzel.'),
('a1_100_restaurant_spicy','restaurant','Restoran','Restaurant','restaurant','Ask About Spicy Food','Acılı olup olmadığını sor','Ask if the curry is spicy.','Körinin acı olup olmadığını sor.','Is the curry very spicy?','Köri çok acı mı?','No, it is mild.','Hayır, hafif acı.'),
('a1_100_restaurant_drink','restaurant','Restoran','Restaurant','restaurant','Order a Drink','İçecek sipariş et','Order orange juice.','Portakal suyu sipariş et.','An orange juice, please.','Bir portakal suyu, lütfen.','Small or large?','Küçük mü büyük mü?'),
('a1_100_restaurant_more','restaurant','Restoran','Restaurant','restaurant','Ask for More Bread','Biraz daha ekmek iste','Ask for more bread.','Biraz daha ekmek iste.','Could we have some more bread?','Biraz daha ekmek alabilir miyiz?','Of course. I will bring some.','Elbette. Getireceğim.'),
('a1_100_restaurant_wrong','restaurant','Restoran','Restaurant','restaurant','Correct an Order','Siparişi düzelt','Say that you ordered tea, not coffee.','Kahve değil çay sipariş ettiğini söyle.','Sorry, I ordered tea, not coffee.','Üzgünüm, kahve değil çay sipariş ettim.','You are right. I will change it.','Haklısınız. Değiştireceğim.'),
('a1_100_restaurant_split','restaurant','Restoran','Restaurant','restaurant','Split the Bill','Hesabı bölüş','Ask to split the bill.','Hesabı bölüşmeyi iste.','Can we pay separately?','Ayrı ayrı ödeyebilir miyiz?','Yes. No problem.','Evet. Sorun değil.'),
('a1_100_restaurant_allergy','restaurant','Restoran','Restaurant','restaurant','Mention an Allergy','Alerjini belirt','Say that you cannot eat nuts.','Kuruyemiş yiyemediğini söyle.','I cannot eat nuts. Is this dish safe?','Kuruyemiş yiyemiyorum. Bu yemek uygun mu?','Yes. This dish has no nuts.','Evet. Bu yemekte kuruyemiş yok.'),
('a1_100_restaurant_dessert','restaurant','Restoran','Restaurant','restaurant','Order Dessert','Tatlı sipariş et','Ask for the dessert menu.','Tatlı menüsünü iste.','Can I see the dessert menu?','Tatlı menüsünü görebilir miyim?','Yes. The apple pie is popular.','Evet. Elmalı turta çok tercih ediliyor.'),
-- PHARMACY: 10 scenes
('a1_100_pharmacy_headache','pharmacy','Eczane','Pharmacy','local_pharmacy','Ask for Headache Medicine','Baş ağrısı ilacı sor','Ask for medicine for a headache.','Baş ağrısı için ilaç sor.','I have a headache. Do you have medicine?','Başım ağrıyor. İlacınız var mı?','Yes. Take one tablet with water.','Evet. Bir tableti suyla alın.'),
('a1_100_pharmacy_cold','pharmacy','Eczane','Pharmacy','local_pharmacy','Ask for Cold Medicine','Soğuk algınlığı ilacı sor','Ask for help with a cold.','Soğuk algınlığı için yardım iste.','I have a cold. What can I take?','Soğuk algınlığım var. Ne alabilirim?','This medicine can help.','Bu ilaç yardımcı olabilir.'),
('a1_100_pharmacy_bandage','pharmacy','Eczane','Pharmacy','local_pharmacy','Buy Bandages','Yara bandı al','Ask for a small box of bandages.','Küçük bir kutu yara bandı iste.','Can I have a box of bandages?','Bir kutu yara bandı alabilir miyim?','Yes. Here you are.','Evet. Buyurun.'),
('a1_100_pharmacy_cream','pharmacy','Eczane','Pharmacy','local_pharmacy','Ask for Skin Cream','Cilt kremi sor','Ask for cream for dry hands.','Kuru eller için krem sor.','Do you have a cream for dry hands?','Kuru eller için kreminiz var mı?','Yes. Try this one.','Evet. Bunu deneyin.'),
('a1_100_pharmacy_open','pharmacy','Eczane','Pharmacy','local_pharmacy','Ask When It Opens','Açılış saatini sor','Ask what time the pharmacy opens.','Eczanenin kaçta açıldığını sor.','What time do you open tomorrow?','Yarın saat kaçta açılıyorsunuz?','We open at eight.','Saat sekizde açılıyoruz.'),
('a1_100_pharmacy_price','pharmacy','Eczane','Pharmacy','local_pharmacy','Ask the Medicine Price','İlaç fiyatını sor','Ask how much the medicine costs.','İlacın fiyatını sor.','How much is this medicine?','Bu ilaç ne kadar?','It is five pounds.','Beş pound.'),
('a1_100_pharmacy_directions','pharmacy','Eczane','Pharmacy','local_pharmacy','Find the Pharmacy','Eczaneyi bul','Ask where the nearest pharmacy is.','En yakın eczanenin yerini sor.','Is there a pharmacy near here?','Buralarda eczane var mı?','Yes. It is next to the bank.','Evet. Bankanın yanında.'),
('a1_100_pharmacy_prescription','pharmacy','Eczane','Pharmacy','local_pharmacy','Show a Prescription','Reçeteni göster','Give the pharmacist your prescription.','Eczacıya reçeteni ver.','I have a prescription for this medicine.','Bu ilaç için reçetem var.','Thank you. I will get it for you.','Teşekkürler. Sizin için hazırlayacağım.'),
('a1_100_pharmacy_drops','pharmacy','Eczane','Pharmacy','local_pharmacy','Ask for Eye Drops','Göz damlası sor','Ask for eye drops.','Göz damlası sor.','My eyes are dry. Do you have eye drops?','Gözlerim kuru. Göz damlanız var mı?','Yes. Use two drops in each eye.','Evet. Her göze iki damla kullanın.'),
('a1_100_pharmacy_water','pharmacy','Eczane','Pharmacy','local_pharmacy','Ask How to Take Medicine','İlacın kullanımını sor','Ask when to take the tablets.','Tabletleri ne zaman alacağını sor.','When should I take these tablets?','Bu tabletleri ne zaman almalıyım?','Take one in the morning.','Sabah bir tane alın.'),
-- CLOTHING STORE: 10 scenes
('a1_100_clothes_size','clothing_store','Giyim mağazası','Clothing store','checkroom','Ask for a Size','Beden sor','Ask for this shirt in a small size.','Bu tişörtün küçük bedenini iste.','Do you have this shirt in small?','Bu tişörtün küçüğü var mı?','Yes. I will look for one.','Evet. Bir tane bakacağım.'),
('a1_100_clothes_try','clothing_store','Giyim mağazası','Clothing store','checkroom','Try on a Jacket','Ceket dene','Ask to try on a jacket.','Bir ceketi denemeyi iste.','Can I try on this jacket?','Bu ceketi deneyebilir miyim?','Of course. The changing room is there.','Tabii. Deneme kabini şurada.'),
('a1_100_clothes_color','clothing_store','Giyim mağazası','Clothing store','checkroom','Find Another Color','Başka renk bul','Ask for the blue shirt.','Mavi gömleği iste.','Do you have this in blue?','Bunun mavisi var mı?','Yes. It is on this shelf.','Evet. Bu rafta.'),
('a1_100_clothes_price','clothing_store','Giyim mağazası','Clothing store','checkroom','Ask the Price','Fiyatı sor','Ask how much the shoes cost.','Ayakkabının fiyatını sor.','How much are these shoes?','Bu ayakkabılar ne kadar?','They are thirty pounds.','Otuz pound.'),
('a1_100_clothes_fit','clothing_store','Giyim mağazası','Clothing store','checkroom','Say It Fits','Üstüne olduğunu söyle','Tell the shop assistant the coat fits.','Satış görevlisine montun olduğunu söyle.','This coat fits me well.','Bu mont üzerime iyi oldu.','Great. Would you like to buy it?','Harika. Satın almak ister misiniz?'),
('a1_100_clothes_large','clothing_store','Giyim mağazası','Clothing store','checkroom','Ask for a Larger Size','Daha büyük beden sor','Ask for a larger pair of trousers.','Daha büyük pantolon iste.','These trousers are small. Do you have a larger size?','Bu pantolon küçük. Daha büyük bedeni var mı?','Yes. Here is a large size.','Evet. Büyük beden burada.'),
('a1_100_clothes_return','clothing_store','Giyim mağazası','Clothing store','checkroom','Return a Shirt','Gömleği iade et','Ask to return a shirt with a receipt.','Fişle gömleği iade etmeyi iste.','I would like to return this shirt. Here is the receipt.','Bu gömleği iade etmek istiyorum. Fiş burada.','Of course. Was there a problem?','Elbette. Bir sorun mu vardı?'),
('a1_100_clothes_cash','clothing_store','Giyim mağazası','Clothing store','checkroom','Pay in Cash','Nakit öde','Ask if you can pay in cash.','Nakit ödeyip ödeyemeyeceğini sor.','Can I pay in cash?','Nakit ödeyebilir miyim?','Yes. The cashier is over there.','Evet. Kasa şurada.'),
('a1_100_clothes_socks','clothing_store','Giyim mağazası','Clothing store','checkroom','Find Socks','Çorap bul','Ask where the socks are.','Çorapların nerede olduğunu sor.','Where can I find the socks?','Çorapları nerede bulabilirim?','They are beside the shoes.','Ayakkabıların yanında.'),
('a1_100_clothes_receipt','clothing_store','Giyim mağazası','Clothing store','checkroom','Ask for a Receipt','Fiş iste','Ask for a receipt after paying.','Ödeme yaptıktan sonra fiş iste.','Can I have a receipt, please?','Fiş alabilir miyim, lütfen?','Certainly. Here you are.','Tabii. Buyurun.'),
-- BUS: 10 scenes
('a1_100_bus_ticket','bus_station','Otobüs durağı','Bus stop','directions_bus','Buy a Bus Ticket','Otobüs bileti al','Buy one ticket to the city center.','Şehir merkezine bir bilet al.','One ticket to the city center, please.','Şehir merkezine bir bilet, lütfen.','That is three pounds.','Üç pound.'),
('a1_100_bus_time','bus_station','Otobüs durağı','Bus stop','directions_bus','Ask When the Bus Comes','Otobüsün ne zaman geleceğini sor','Ask when the next bus arrives.','Sonraki otobüsün ne zaman geleceğini sor.','When is the next bus?','Sonraki otobüs ne zaman?','It comes in ten minutes.','On dakika içinde geliyor.'),
('a1_100_bus_stop','bus_station','Otobüs durağı','Bus stop','directions_bus','Find the Right Stop','Doğru durağı bul','Ask if this bus goes to the museum.','Bu otobüsün müzeye gidip gitmediğini sor.','Does this bus go to the museum?','Bu otobüs müzeye gider mi?','Yes. Get off at the third stop.','Evet. Üçüncü durakta inin.'),
('a1_100_bus_card','bus_station','Otobüs durağı','Bus stop','directions_bus','Use a Travel Card','Ulaşım kartı kullan','Ask if you can use your travel card.','Ulaşım kartını kullanıp kullanamayacağını sor.','Can I use this travel card?','Bu ulaşım kartını kullanabilir miyim?','Yes. Please touch it here.','Evet. Lütfen buraya dokundurun.'),
('a1_100_bus_late','bus_station','Otobüs durağı','Bus stop','directions_bus','Ask About a Late Bus','Geciken otobüsü sor','Ask why the bus is late.','Otobüsün neden geciktiğini sor.','Is the bus late today?','Otobüs bugün gecikti mi?','Yes. It is about five minutes late.','Evet. Yaklaşık beş dakika gecikti.'),
('a1_100_bus_window','bus_station','Otobüs durağı','Bus stop','directions_bus','Choose a Seat','Koltuk seç','Ask if the window seat is free.','Cam kenarı koltuğun boş olup olmadığını sor.','Is this window seat free?','Bu cam kenarı koltuk boş mu?','Yes, you can sit there.','Evet, oturabilirsiniz.'),
('a1_100_bus_bag','bus_station','Otobüs durağı','Bus stop','directions_bus','Put a Bag Away','Çantanı yerleştir','Ask where to put your bag.','Çantanı nereye koyacağını sor.','Where can I put my bag?','Çantamı nereye koyabilirim?','You can put it under your seat.','Koltuğunuzun altına koyabilirsiniz.'),
('a1_100_bus_passenger','bus_station','Otobüs durağı','Bus stop','directions_bus','Ask for Help on the Bus','Otobüste yardım iste','Ask the driver to stop at the station.','Şoförden istasyonda durmasını iste.','Please tell me when we reach the station.','İstasyona varınca lütfen bana söyleyin.','Of course. I will tell you.','Elbette. Size söylerim.'),
('a1_100_bus_transfer','bus_station','Otobüs durağı','Bus stop','directions_bus','Change Buses','Otobüs değiştir','Ask where to change for bus number five.','Beş numaralı otobüs için nerede değişeceğini sor.','Where do I change for bus number five?','Beş numaralı otobüs için nerede aktarma yaparım?','Change at the next station.','Sonraki istasyonda değiştirin.'),
('a1_100_bus_lost','bus_station','Otobüs durağı','Bus stop','directions_bus','Ask for the Bus Station','Otobüs terminalini sor','Ask how to get to the bus station.','Otobüs terminaline nasıl gideceğini sor.','How can I get to the bus station?','Otobüs terminaline nasıl gidebilirim?','Take bus number two.','İki numaralı otobüse binin.'),
-- TRAIN: 10 scenes
('a1_100_train_ticket','train_station','Tren istasyonu','Train station','train','Buy a Train Ticket','Tren bileti al','Buy a ticket to Oxford.','Oxford için bilet al.','A ticket to Oxford, please.','Oxford’a bir bilet, lütfen.','Single or return?','Tek yön mü gidiş dönüş mü?'),
('a1_100_train_platform','train_station','Tren istasyonu','Train station','train','Find the Platform','Peronu bul','Ask which platform the train uses.','Trenin hangi perondan kalktığını sor.','Which platform is the London train on?','Londra treni hangi peronda?','Platform four.','Dördüncü peron.'),
('a1_100_train_time','train_station','Tren istasyonu','Train station','train','Ask the Train Time','Tren saatini sor','Ask when the train leaves.','Trenin ne zaman kalktığını sor.','What time does the train leave?','Tren saat kaçta kalkıyor?','It leaves at half past nine.','Dokuz buçukta kalkıyor.'),
('a1_100_train_return','train_station','Tren istasyonu','Train station','train','Buy a Return Ticket','Gidiş dönüş bilet al','Ask for a return ticket.','Gidiş dönüş bilet iste.','Can I have a return ticket to Bath?','Bath’a gidiş dönüş bilet alabilir miyim?','Yes. That is twenty pounds.','Evet. Yirmi pound.'),
('a1_100_train_delay','train_station','Tren istasyonu','Train station','train','Ask About a Delay','Gecikmeyi sor','Ask if the train is delayed.','Trenin gecikip gecikmediğini sor.','Is the train to York on time?','York treni zamanında mı?','No. It is ten minutes late.','Hayır. On dakika gecikti.'),
('a1_100_train_seat','train_station','Tren istasyonu','Train station','train','Find Your Seat','Koltuk numaranı bul','Ask where seat 14 is.','14 numaralı koltuğun nerede olduğunu sor.','Where is seat fourteen, please?','On dört numaralı koltuk nerede, lütfen?','It is by the window in this car.','Bu vagonda cam kenarında.'),
('a1_100_train_coffee','train_station','Tren istasyonu','Train station','train','Buy Coffee on the Train','Trende kahve al','Ask for coffee on the train.','Trende kahve iste.','Can I buy a coffee here?','Buradan kahve alabilir miyim?','Yes. I can bring one now.','Evet. Şimdi getirebilirim.'),
('a1_100_train_exit','train_station','Tren istasyonu','Train station','train','Find the Station Exit','İstasyon çıkışını bul','Ask for the station exit.','İstasyon çıkışını sor.','Excuse me. Where is the exit?','Affedersiniz. Çıkış nerede?','Go straight and turn left.','Düz gidip sola dönün.'),
('a1_100_train_luggage','train_station','Tren istasyonu','Train station','train','Find Lost Luggage','Kayıp çantanı bul','Tell staff you lost a small bag.','Görevliye küçük bir çanta kaybettiğini söyle.','I lost my small blue bag.','Küçük mavi çantamı kaybettim.','Please ask at the information desk.','Lütfen danışmaya sorun.'),
('a1_100_train_toilet','train_station','Tren istasyonu','Train station','train','Find the Toilet','Tuvaleti bul','Ask where the toilet is.','Tuvaletin nerede olduğunu sor.','Where is the toilet on this train?','Bu trende tuvalet nerede?','It is at the end of the car.','Vagonun sonunda.'),
-- AIRPORT: 10 scenes
('a1_100_airport_checkin','airport','Havalimanı','Airport','flight','Check In for a Flight','Uçuş için check-in yap','Check in for your flight to Rome.','Roma uçuşun için check-in yap.','I am flying to Rome. Here is my passport.','Roma’ya uçuyorum. Pasaportum burada.','Thank you. Do you have a bag to check?','Teşekkürler. Vereceğiniz bagaj var mı?'),
('a1_100_airport_bag','airport','Havalimanı','Airport','flight','Check a Bag','Bagaj ver','Ask where to leave your suitcase.','Bavulunu nereye bırakacağını sor.','Where can I leave my suitcase?','Bavulumu nereye bırakabilirim?','Put it on the belt, please.','Lütfen banda koyun.'),
('a1_100_airport_gate','airport','Havalimanı','Airport','flight','Find the Gate','Kapıyı bul','Ask where gate twelve is.','On iki numaralı kapının yerini sor.','Where is gate twelve?','On iki numaralı kapı nerede?','Go upstairs and turn right.','Üst kata çıkıp sağa dönün.'),
('a1_100_airport_time','airport','Havalimanı','Airport','flight','Ask About Boarding','Uçağa biniş saatini sor','Ask when boarding starts.','Uçağa binişin ne zaman başlayacağını sor.','What time does boarding start?','Uçağa biniş saat kaçta başlıyor?','It starts at three o’clock.','Saat üçte başlıyor.'),
('a1_100_airport_window','airport','Havalimanı','Airport','flight','Request a Window Seat','Cam kenarı koltuk iste','Ask for a window seat.','Cam kenarı koltuk iste.','Can I have a window seat, please?','Cam kenarı koltuk alabilir miyim, lütfen?','I will check. Yes, seat twelve A.','Kontrol edeceğim. Evet, 12A koltuğu.'),
('a1_100_airport_security','airport','Havalimanı','Airport','flight','Ask About Security','Güvenlik kontrolünü sor','Ask where the security check is.','Güvenlik kontrolünün nerede olduğunu sor.','Where is the security check?','Güvenlik kontrolü nerede?','It is straight ahead.','Tam ileride.'),
('a1_100_airport_water','airport','Havalimanı','Airport','flight','Buy Water','Su al','Ask where to buy water.','Nereden su alacağını sor.','Where can I buy a bottle of water?','Bir şişe suyu nereden alabilirim?','There is a shop next to gate six.','Altıncı kapının yanında bir dükkân var.'),
('a1_100_airport_delayed','airport','Havalimanı','Airport','flight','Ask About a Flight Delay','Uçuş gecikmesini sor','Ask if flight 208 is delayed.','208 numaralı uçuşun gecikip gecikmediğini sor.','Is flight two oh eight delayed?','208 numaralı uçuş gecikti mi?','Yes. It is thirty minutes late.','Evet. Otuz dakika gecikti.'),
('a1_100_airport_help','airport','Havalimanı','Airport','flight','Ask for Assistance','Yardım iste','Ask for help with a heavy bag.','Ağır çanta için yardım iste.','Could you help me with this bag?','Bu çantayla bana yardım edebilir misiniz?','Of course. I can carry it.','Elbette. Taşıyabilirim.'),
('a1_100_airport_arrival','airport','Havalimanı','Airport','flight','Find Arrivals','Gelen yolcu bölümünü bul','Ask where arrivals is.','Gelen yolcu bölümünün nerede olduğunu sor.','Where is the arrivals hall?','Gelen yolcu salonu nerede?','Go down one floor.','Bir kat aşağı inin.'),
-- LIBRARY: 10 scenes
('a1_100_library_card','library','Kütüphane','Library','local_library','Get a Library Card','Kütüphane kartı al','Ask how to get a library card.','Kütüphane kartını nasıl alacağını sor.','How can I get a library card?','Kütüphane kartını nasıl alabilirim?','Please show me your ID.','Lütfen kimliğinizi gösterin.'),
('a1_100_library_book','library','Kütüphane','Library','local_library','Find an English Book','İngilizce kitap bul','Ask where the English books are.','İngilizce kitapların nerede olduğunu sor.','Where are the English books?','İngilizce kitaplar nerede?','They are on the second floor.','İkinci kattalar.'),
('a1_100_library_borrow','library','Kütüphane','Library','local_library','Borrow a Book','Kitap ödünç al','Ask to borrow this book.','Bu kitabı ödünç almayı sor.','Can I borrow this book?','Bu kitabı ödünç alabilir miyim?','Yes. Please use your library card.','Evet. Lütfen kütüphane kartınızı kullanın.'),
('a1_100_library_return','library','Kütüphane','Library','local_library','Return a Book','Kitap iade et','Return a book to the desk.','Bir kitabı masaya iade et.','I would like to return this book.','Bu kitabı iade etmek istiyorum.','Thank you. I will take it.','Teşekkürler. Alıyorum.'),
('a1_100_library_due','library','Kütüphane','Library','local_library','Ask When a Book Is Due','İade tarihini sor','Ask when to return the book.','Kitabı ne zaman iade edeceğini sor.','When do I need to return it?','Onu ne zaman iade etmeliyim?','Please bring it back next Friday.','Lütfen gelecek cuma getirin.'),
('a1_100_library_quiet','library','Kütüphane','Library','local_library','Find a Quiet Room','Sessiz oda bul','Ask for a quiet place to study.','Ders çalışmak için sessiz bir yer sor.','Is there a quiet room for study?','Ders çalışmak için sessiz bir oda var mı?','Yes. It is on this floor.','Evet. Bu katta.'),
('a1_100_library_computer','library','Kütüphane','Library','local_library','Use a Computer','Bilgisayar kullan','Ask if a computer is free.','Bir bilgisayarın boş olup olmadığını sor.','Is this computer free?','Bu bilgisayar boş mu?','Yes. You can use it for one hour.','Evet. Bir saat kullanabilirsiniz.'),
('a1_100_library_open','library','Kütüphane','Library','local_library','Ask When It Closes','Kapanış saatini sor','Ask what time the library closes.','Kütüphanenin kaçta kapandığını sor.','What time does the library close today?','Kütüphane bugün saat kaçta kapanıyor?','It closes at six.','Saat altıda kapanıyor.'),
('a1_100_library_map','library','Kütüphane','Library','local_library','Find the Children’s Area','Çocuk bölümünü bul','Ask where the children’s books are.','Çocuk kitaplarının nerede olduğunu sor.','Where are the children’s books?','Çocuk kitapları nerede?','They are next to the front desk.','Danışmanın yanında.'),
('a1_100_library_fine','library','Kütüphane','Library','local_library','Ask About a Fine','Gecikme ücretini sor','Ask if you have a late fee.','Gecikme ücretin olup olmadığını sor.','Do I have a late fee?','Gecikme ücretim var mı?','No. You returned the book on time.','Hayır. Kitabı zamanında getirdiniz.'),
-- PARK AND CITY: 10 scenes
('a1_100_city_directions','city','Şehir merkezi','City','location_city','Find the Museum','Müzeyi bul','Ask how to get to the museum.','Müzeye nasıl gideceğini sor.','Excuse me. How do I get to the museum?','Affedersiniz. Müzeye nasıl gidebilirim?','Go straight and turn left.','Düz gidip sola dönün.'),
('a1_100_city_busstop','city','Şehir merkezi','City','location_city','Find a Bus Stop','Otobüs durağı bul','Ask where the nearest bus stop is.','En yakın otobüs durağını sor.','Where is the nearest bus stop?','En yakın otobüs durağı nerede?','It is across from the bank.','Bankanın karşısında.'),
('a1_100_city_photo','city','Şehir merkezi','City','location_city','Ask for a Photo','Fotoğraf çektir','Ask someone to take your photo.','Birinden fotoğrafını çekmesini iste.','Could you take a photo of me, please?','Benim fotoğrafımı çekebilir misiniz, lütfen?','Sure. Stand by the tree.','Tabii. Ağacın yanında dur.'),
('a1_100_city_meet','city','Şehir merkezi','City','location_city','Meet a New Friend','Yeni biriyle tanış','Introduce yourself in the park.','Parkta kendini tanıt.','Hi, I am Alex. What is your name?','Merhaba, ben Alex. Adın ne?','I am Sam. Nice to meet you.','Ben Sam. Tanıştığımıza memnun oldum.'),
('a1_100_city_time','city','Şehir merkezi','City','location_city','Ask the Time','Saati sor','Ask someone for the time.','Birine saati sor.','Excuse me. What time is it?','Affedersiniz. Saat kaç?','It is half past two.','İki buçuk.'),
('a1_100_city_toilet','city','Şehir merkezi','City','location_city','Find a Public Toilet','Halka açık tuvalet bul','Ask where the public toilet is.','Halka açık tuvaletin nerede olduğunu sor.','Is there a public toilet near here?','Buralarda halka açık tuvalet var mı?','Yes. It is inside the park.','Evet. Parkın içinde.'),
('a1_100_city_weather','city','Şehir merkezi','City','location_city','Talk About the Weather','Hava hakkında konuş','Start a simple conversation about the weather.','Hava hakkında basit bir sohbet başlat.','It is a lovely day, isn’t it?','Güzel bir gün, değil mi?','Yes. The sun is warm today.','Evet. Bugün güneş sıcak.'),
('a1_100_city_taxi','city','Şehir merkezi','City','location_city','Call a Taxi','Taksi çağır','Ask someone where to get a taxi.','Birine nereden taksi bulacağını sor.','Where can I get a taxi?','Nereden taksi bulabilirim?','There is a taxi stand over there.','Şurada bir taksi durağı var.'),
('a1_100_city_shop','city','Şehir merkezi','City','location_city','Find a Post Office','Postane bul','Ask where the post office is.','Postanenin nerede olduğunu sor.','Can you tell me where the post office is?','Postanenin nerede olduğunu söyleyebilir misiniz?','It is next to the supermarket.','Süpermarketin yanında.'),
('a1_100_city_goodbye','city','Şehir merkezi','City','location_city','Say Goodbye','Vedalaş','End a short conversation politely.','Kısa bir sohbeti kibarca bitir.','It was nice talking to you. I have to go now.','Seninle konuşmak güzeldi. Şimdi gitmem gerek.','Nice talking to you too. Have a good day!','Benim için de güzeldi. İyi günler!');

-- Ensure all places and the A1 path exist. New places follow the current path.
INSERT INTO public.dialogue_locations (id,title_tr,title_en,description_tr,description_en,icon_key)
SELECT DISTINCT location_id,location_tr,location_en,'A1 günlük konuşma senaryoları.',
       'A1 everyday conversation scenarios.',location_icon FROM a1_seed
ON CONFLICT (id) DO UPDATE SET title_tr=EXCLUDED.title_tr,title_en=EXCLUDED.title_en,
  description_tr=EXCLUDED.description_tr,description_en=EXCLUDED.description_en,
  icon_key=EXCLUDED.icon_key,is_active=TRUE;

WITH new_places AS (
  SELECT s.location_id,
         COALESCE(existing.sequence_no,
           (SELECT COALESCE(MAX(sequence_no),0) FROM public.dialogue_level_locations WHERE level_code='A1')
           + row_number() OVER (ORDER BY min(s.content_key)))::smallint AS seq
  FROM a1_seed s LEFT JOIN public.dialogue_level_locations existing
    ON existing.level_code='A1' AND existing.location_id=s.location_id
  GROUP BY s.location_id,existing.sequence_no
)
INSERT INTO public.dialogue_level_locations(level_code,location_id,sequence_no,is_active)
SELECT 'A1',location_id,seq,TRUE FROM new_places
ON CONFLICT (level_code,location_id) DO UPDATE SET is_active=TRUE;

WITH numbered AS (
 SELECT s.*,
   COALESCE((SELECT max(old.sequence_no) FROM public.dialogue_scenarios old
             WHERE old.level_code='A1' AND old.location_id=s.location_id),0)
     + row_number() OVER (PARTITION BY s.location_id ORDER BY s.content_key) AS seq,
   lag(s.content_key) OVER (PARTITION BY s.location_id ORDER BY s.content_key) AS previous_key
 FROM a1_seed s
)
INSERT INTO public.dialogue_scenarios
 (id,level_code,location_id,sequence_no,title_tr,title_en,briefing_tr,briefing_en,
  objective_tr,objective_en,unlock_after_scenario_id,reward_xp,is_active)
SELECT s.content_key,'A1',s.location_id,s.seq::smallint,
       s.title_tr,s.title_en,s.objective_tr,s.objective_en,
       s.objective_tr,s.objective_en,
       NULL,10,TRUE
FROM numbered s
ON CONFLICT (id) DO UPDATE SET title_tr=EXCLUDED.title_tr,title_en=EXCLUDED.title_en,
  briefing_tr=EXCLUDED.briefing_tr,briefing_en=EXCLUDED.briefing_en,
  objective_tr=EXCLUDED.objective_tr,objective_en=EXCLUDED.objective_en,
  unlock_after_scenario_id=EXCLUDED.unlock_after_scenario_id,is_active=TRUE;

-- Link each scene to the previous one in the same place after all parents exist.
WITH ordered AS (
 SELECT content_key,
        lag(content_key) OVER (PARTITION BY location_id ORDER BY content_key) AS previous_key
 FROM a1_seed
)
UPDATE public.dialogue_scenarios target
SET unlock_after_scenario_id=ordered.previous_key
FROM ordered
WHERE target.id=ordered.content_key;

-- Assign fresh global A1 sequence numbers after all existing dialogues. Existing
-- seed rows keep their sequence on rerun, avoiding unique(level,sequence_no) errors.
WITH fresh AS (
  SELECT s.content_key,
    (SELECT COALESCE(MAX(sequence_no),0) FROM public.dialogues WHERE level='A1')
      + row_number() OVER (ORDER BY s.content_key) AS seq
  FROM a1_seed s
  LEFT JOIN public.dialogues d ON d.content_key=s.content_key
  WHERE d.id IS NULL
)
INSERT INTO public.dialogues
 (content_key,title,title_tr,level,category,description,sequence_no,is_active,scenario_id)
SELECT s.content_key,s.title_en,s.title_tr,'A1',s.location_tr,s.objective_tr,
       COALESCE(d.sequence_no,f.seq)::integer,TRUE,s.content_key
FROM a1_seed s
LEFT JOIN public.dialogues d ON d.content_key=s.content_key
LEFT JOIN fresh f ON f.content_key=s.content_key
ON CONFLICT (content_key) WHERE content_key IS NOT NULL DO UPDATE SET
 title=EXCLUDED.title,title_tr=EXCLUDED.title_tr,level='A1',category=EXCLUDED.category,
 description=EXCLUDED.description,is_active=TRUE,scenario_id=EXCLUDED.scenario_id;

DELETE FROM public.dialogue_lines l USING public.dialogues d
WHERE d.content_key IN (SELECT content_key FROM a1_seed) AND l.dialogue_id=d.id;
INSERT INTO public.dialogue_lines(dialogue_id,line_no,speaker,text_en,text_tr)
SELECT d.id,v.line_no,v.speaker,v.text_en,v.text_tr
FROM a1_seed s JOIN public.dialogues d ON d.content_key=s.content_key
CROSS JOIN LATERAL (VALUES
 (0,'You','Hello. '||s.ask_en,'Merhaba. '||s.ask_tr),
 (1,'Staff',s.answer_en,s.answer_tr),
 (2,'You','Thank you.','Teşekkür ederim.'),
 (3,'Staff','You are welcome. Have a nice day!','Rica ederim. İyi günler!')
) v(line_no,speaker,text_en,text_tr);

DELETE FROM public.dialogue_quiz_questions q USING public.dialogues d
WHERE d.content_key IN (SELECT content_key FROM a1_seed) AND q.dialogue_id=d.id;
INSERT INTO public.dialogue_quiz_questions
 (dialogue_id,order_index,prompt,options,correct_index,explanation)
SELECT d.id,0,'What does the visitor want?',
 ARRAY[s.objective_en,
   (SELECT x.objective_en FROM a1_seed x WHERE x.content_key<>s.content_key
     AND x.objective_en<>s.objective_en ORDER BY x.content_key LIMIT 1),
   (SELECT x.objective_en FROM a1_seed x WHERE x.content_key<>s.content_key
     AND x.objective_en<>s.objective_en
     AND x.objective_en<>(SELECT y.objective_en FROM a1_seed y
       WHERE y.content_key<>s.content_key AND y.objective_en<>s.objective_en
       ORDER BY y.content_key LIMIT 1)
     ORDER BY x.content_key LIMIT 1)]::text[],0,
 'The visitor asks for this in the dialogue: '||s.objective_en
FROM a1_seed s JOIN public.dialogues d ON d.content_key=s.content_key;

COMMIT;

-- Verify: this seed adds 110 active A1 dialogues.
SELECT count(*) AS active_a1_dialogues,
       count(DISTINCT scenario_id) AS linked_scenarios,
       (SELECT count(*) FROM public.dialogue_lines l JOIN public.dialogues d ON d.id=l.dialogue_id
        WHERE d.level='A1' AND d.content_key LIKE 'a1_100_%') AS seeded_lines,
       (SELECT count(*) FROM public.dialogue_quiz_questions q JOIN public.dialogues d ON d.id=q.dialogue_id
        WHERE d.level='A1' AND d.content_key LIKE 'a1_100_%') AS seeded_quizzes
FROM public.dialogues WHERE level='A1' AND is_active;
