-- LUGHZ 030: add the 30 new worlds required by the 5,000-stage catalogue.
-- Additive and idempotent. Does not update or delete any existing world.
begin;

create temporary table _lughz_5000_world_seed (
  id integer primary key, title text not null, subtitle text not null,
  emoji text not null, theme_color text not null, unlock_after integer not null
) on commit drop;

insert into _lughz_5000_world_seed values
(21,'مختبر العلوم','تجارب ومفاهيم من العلوم الطبيعية','🔬','#4387C7',20),
(22,'مملكة البحار','أسرار المحيطات والكائنات البحرية','🐠','#287F9E',21),
(23,'غابة الحياة','أنماط الكائنات والبيئات','🌳','#4C9365',22),
(24,'مدينة الابتكار','أفكار واختراعات وتقنيات','💡','#D49A3A',23),
(25,'أرشيف الحضارات','آثار وتاريخ وفنون إنسانية','🏛️','#9B775A',24),
(26,'قمة الجغرافيا','تضاريس ومناخ وخرائط','🧭','#5B9D9B',25),
(27,'فضاء النجوم','رصد وأجرام وظواهر فلكية','🌌','#635FAD',26),
(28,'وادي الكلمات','لغة ومفردات وبلاغة','📚','#B36B88',27),
(29,'قلعة المنطق','استنتاج وتصنيف وربط أدلة','🕵️','#647A9B',28),
(30,'متاهة الألوان','أنماط بصرية وملاحظة','🎨','#C06D65',29),
(31,'عالم الطاقة','حركة وقوى وتحولات','⚡','#D39D35',30),
(32,'ورشة الاختراع','أدوات وآلات وتصميم','⚙️','#7E8794',31),
(33,'مرفأ المعرفة','ملاحة ومصادر ومعلومات','⚓','#428C9C',32),
(34,'حديقة الأحياء','نباتات وأعضاء وتكيف','🌿','#57966F',33),
(35,'مرصد الطقس','غلاف جوي وظواهر مناخية','🌦️','#6D8FB7',34),
(36,'جسر اللغات','تراكيب ومعانٍ وأساليب','🌐','#8B79B2',35),
(37,'جزيرة الذاكرة','ذاكرة وتركيز ومطابقة','🧠','#A078B7',36),
(38,'واحة الألغاز','ألغاز متنوعة ومهام تفكير','🔐','#B08A54',37),
(39,'مختبر الأنماط','تسلسلات مرئية وعلاقات','🔷','#4C9EAE',38),
(40,'بوابة الاستنتاج','أدلة ومقارنات واستنباط','🚪','#7B8AA5',39),
(41,'مسار الطبيعة','بيئات وتنوع حيوي','🦋','#62A16D',40),
(42,'قصر الفنون','ألوان وتصميم وأشكال','🎭','#AF748E',41),
(43,'مكتبة الحكم','أمثال ومعرفة ولغة','📜','#A68A59',42),
(44,'مسرح الأدلة','قراءة مشاهد وملاحظات','🎬','#6987A5',43),
(45,'ميدان العلاقات','وصل وتصنيف وروابط','🌉','#4E9A9B',44),
(46,'سراديب المتاهات','مسارات وتخطيط مكاني','🧩','#8271B4',45),
(47,'شاطئ التصنيف','مجموعات وخصائص مشتركة','🐚','#4E9BA6',46),
(48,'محطة الزمن','مراحل وتسلسل أحداث','⏳','#A48B5F',47),
(49,'مدينة الروبوت','تقنية وأنظمة وذكاء آلي','🤖','#6E8EA4',48),
(50,'قمة الإبداع','تحديات ختامية متعددة الأنماط','💎','#B68A48',49);

do $$
begin
  if exists (
    select 1 from _lughz_5000_world_seed s
    join public.worlds w on w.id=s.id
    where w.title is distinct from s.title
  ) then
    raise exception 'LUGHZ 5000 stopped: one of world IDs 21..50 is already used by different content.';
  end if;
end $$;

insert into public.worlds(
  id,title,subtitle,sort_order,is_published,emoji,theme_color,unlock_after,description,is_live_managed
)
select id,title,subtitle,id,true,emoji,theme_color,unlock_after,subtitle,false
from _lughz_5000_world_seed
on conflict(id) do nothing;

do $$
declare v_count integer;
begin
  select count(*) into v_count
  from public.worlds w join _lughz_5000_world_seed s on s.id=w.id
  where w.is_published and w.title=s.title;
  if v_count <> 30 then
    raise exception 'LUGHZ 5000 world verification failed: expected 30 published worlds, found %',v_count;
  end if;
end $$;

commit;
