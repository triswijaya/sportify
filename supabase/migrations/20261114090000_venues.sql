-- Venues: the places people play at, shown on the dashboard.
-- Reference data like the sports catalog: read by every signed-in user, changed only through migrations.

create table public.venues (
  slug          text primary key check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name          text not null check (char_length(name) between 1 and 80),
  address       text not null check (char_length(address) between 1 and 200),
  city          text not null,
  area          text not null,
  description   text not null check (char_length(description) <= 300),
  opens_at      time not null,
  closes_at     time not null,
  rating        numeric(2, 1) not null check (rating between 0 and 5),
  review_count  integer not null default 0 check (review_count >= 0),
  amenities     text[] not null default '{}'
                check (amenities <@ array['fields', 'lights', 'referees', 'parking', 'restrooms', 'seating', 'food',
                                          'wifi', 'locker_rooms', 'equipment_rental']),
  sort_order    integer not null default 0,
  check (opens_at < closes_at)
);

comment on table public.venues is 'Places to play. Reference data: change it only through migrations.';

insert into public.venues
  (slug, name, address, city, area, description, opens_at, closes_at, rating, review_count, amenities, sort_order)
values
  ('harborfield', 'Harborfield Sports Complex', 'Jl. Sudirman No. 12, Jakarta Pusat', 'Jakarta', 'Downtown',
   'Outdoor fields and courts with floodlights and referee services.', '07:00', '22:00', 4.8, 4,
   '{fields,lights,referees,parking,restrooms,locker_rooms}', 1),
  ('bsd-sports-center', 'BSD Sports Center', 'Jl. BSD Raya Utama, Tangerang Selatan', 'Tangerang', 'BSD City',
   'Premium sports facilities with modern amenities and professional coaching.', '06:00', '23:00', 4.5, 2,
   '{fields,lights,parking,food,seating,wifi}', 2),
  ('riverside', 'Riverside Basketball Court', 'Jl. Gatot Subroto No. 88, Jakarta Selatan', 'Jakarta', 'Gatot Subroto',
   'Indoor and outdoor basketball courts with LED lighting and climate control.', '06:00', '21:00', 4.6, 2,
   '{lights,referees,locker_rooms,equipment_rental,wifi}', 3);

-- Read only for signed-in users; nobody writes through the API.
revoke all on table public.venues from anon, authenticated;
grant select on table public.venues to authenticated;

alter table public.venues enable row level security;

create policy "Signed-in users can read venues"
  on public.venues for select
  to authenticated
  using (true);
