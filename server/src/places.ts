import type { Env } from './util';

export const STATES = [
  'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chhattisgarh', 'Goa', 'Gujarat', 'Haryana', 'Himachal Pradesh',
  'Jharkhand', 'Karnataka', 'Kerala', 'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya', 'Mizoram', 'Nagaland', 'Odisha',
  'Punjab', 'Rajasthan', 'Sikkim', 'Tamil Nadu', 'Telangana', 'Tripura', 'Uttar Pradesh', 'Uttarakhand', 'West Bengal',
  'Andaman and Nicobar Islands', 'Chandigarh', 'Dadra and Nagar Haveli and Daman and Diu', 'Delhi', 'Jammu and Kashmir',
  'Ladakh', 'Lakshadweep', 'Puducherry',
];

// City, State. Used when no map key is set, and always shown first for city names.
const CITIES = `Agra,UP|Ahmedabad,GJ|Ajmer,RJ|Aligarh,UP|Allahabad (Prayagraj),UP|Prayagraj,UP|Amritsar,PB|Aurangabad,MH|Ayodhya,UP|Bareilly,UP|Belgaum,KA|Bengaluru,KA|Bhopal,MP|Bhubaneswar,OD|Bikaner,RJ|Chandigarh,CH|Chennai,TN|Coimbatore,TN|Cuttack,OD|Dehradun,UK|Delhi,DL|New Delhi,DL|Dhanbad,JH|Durgapur,WB|Faridabad,HR|Gaya,BR|Ghaziabad,UP|Gorakhpur,UP|Greater Noida,UP|Gurugram,HR|Guwahati,AS|Gwalior,MP|Haridwar,UK|Hubli,KA|Hyderabad,TG|Indore,MP|Jabalpur,MP|Jaipur,RJ|Jalandhar,PB|Jammu,JK|Jamshedpur,JH|Jhansi,UP|Jodhpur,RJ|Kanpur,UP|Kochi,KL|Kolhapur,MH|Kolkata,WB|Kota,RJ|Kozhikode,KL|Lucknow,UP|Ludhiana,PB|Madurai,TN|Mangaluru,KA|Mathura,UP|Meerut,UP|Moradabad,UP|Mumbai,MH|Muzaffarpur,BR|Mysuru,KA|Nagpur,MH|Nashik,MH|Navi Mumbai,MH|Noida,UP|Panipat,HR|Patna,BR|Puducherry,PY|Pune,MH|Raipur,CG|Rajkot,GJ|Ranchi,JH|Rishikesh,UK|Rohtak,HR|Saharanpur,UP|Shimla,HP|Siliguri,WB|Sonipat,HR|Srinagar,JK|Surat,GJ|Thane,MH|Thiruvananthapuram,KL|Tiruchirappalli,TN|Udaipur,RJ|Ujjain,MP|Unnao,UP|Vadodara,GJ|Varanasi,UP|Vijayawada,AP|Visakhapatnam,AP|Warangal,TG|Darbhanga,BR|Bhagalpur,BR|Purnia,BR|Begusarai,BR|Sitamarhi,BR|Madhubani,BR|Samastipur,BR|Hajipur,BR|Ara,BR|Siwan,BR|Motihari,BR|Bodh Gaya,BR|Deoghar,JH|Bokaro,JH|Hazaribagh,JH|Asansol,WB|Howrah,WB|Kharagpur,WB|Mathura Vrindavan,UP|Vrindavan,UP|Firozabad,UP|Etawah,UP|Sultanpur,UP|Raebareli,UP|Barabanki,UP|Sitapur,UP|Hardoi,UP|Lakhimpur,UP|Shahjahanpur,UP|Faizabad,UP|Basti,UP|Azamgarh,UP|Jaunpur,UP|Mirzapur,UP|Gonda,UP|Bahraich,UP|Muzaffarnagar,UP|Bulandshahr,UP|Hapur,UP|Ambala,HR|Karnal,HR|Hisar,HR|Panchkula,HR|Mohali,PB|Patiala,PB|Bathinda,PB|Nainital,UK|Haldwani,UK|Roorkee,UK|Mussoorie,UK|Manali,HP|Dharamshala,HP|Solan,HP|Alwar,RJ|Bhilwara,RJ|Sikar,RJ|Pushkar,RJ|Gandhinagar,GJ|Bhavnagar,GJ|Jamnagar,GJ|Anand,GJ|Vapi,GJ|Lonavala,MH|Solapur,MH|Amravati,MH|Shirdi,MH|Mahabaleshwar,MH|Panaji,GA|Margao,GA|Mapusa,GA|Mysore,KA|Tumakuru,KA|Davanagere,KA|Shivamogga,KA|Udupi,KA|Hosur,TN|Vellore,TN|Salem,TN|Erode,TN|Tirupati,AP|Guntur,AP|Nellore,AP|Kakinada,AP|Karimnagar,TG|Nizamabad,TG|Thrissur,KL|Kollam,KL|Alappuzha,KL|Kannur,KL|Rourkela,OD|Puri,OD|Sambalpur,OD|Bilaspur,CG|Durg,CG|Bhilai,CG|Sagar,MP|Rewa,MP|Satna,MP|Shillong,ML|Agartala,TR|Imphal,MN|Aizawl,MZ|Kohima,NL|Itanagar,AR|Gangtok,SK|Dibrugarh,AS|Jorhat,AS|Silchar,AS|Leh,LA|Port Blair,AN`;

const ST: Record<string, string> = {
  UP: 'Uttar Pradesh', GJ: 'Gujarat', RJ: 'Rajasthan', PB: 'Punjab', MH: 'Maharashtra', KA: 'Karnataka', MP: 'Madhya Pradesh',
  OD: 'Odisha', CH: 'Chandigarh', TN: 'Tamil Nadu', UK: 'Uttarakhand', DL: 'Delhi', JH: 'Jharkhand', WB: 'West Bengal',
  BR: 'Bihar', HR: 'Haryana', AS: 'Assam', TG: 'Telangana', JK: 'Jammu and Kashmir', KL: 'Kerala', PY: 'Puducherry',
  CG: 'Chhattisgarh', HP: 'Himachal Pradesh', AP: 'Andhra Pradesh', GA: 'Goa', ML: 'Meghalaya', TR: 'Tripura', MN: 'Manipur',
  MZ: 'Mizoram', NL: 'Nagaland', AR: 'Arunachal Pradesh', SK: 'Sikkim', LA: 'Ladakh', AN: 'Andaman and Nicobar Islands',
};

export const CITY_LIST = CITIES.split('|').map((x) => {
  const [city, s] = x.split(',');
  return { city, state: ST[s] || s };
});

export interface Place { name: string; full: string; city: string }

/** Finds the city in an address like "Charbagh, Lucknow, Uttar Pradesh, India". */
export function cityFrom(address: string): string {
  const parts = address.split(',').map((s) => s.trim()).filter(Boolean).filter((p) => !/^india$/i.test(p) && !/^\d{6}$/.test(p));
  const known = parts.find((p) => CITY_LIST.some((c) => c.city.toLowerCase() === p.toLowerCase()));
  if (known) return CITY_LIST.find((c) => c.city.toLowerCase() === known.toLowerCase())!.city;
  const si = parts.findIndex((p) => STATES.some((s) => s.toLowerCase() === p.replace(/\s*\d{6}$/, '').toLowerCase()));
  if (si > 0) return parts[si - 1];
  return parts.length > 1 ? parts[parts.length - 1] : parts[0] || address;
}

function localPlaces(q: string): Place[] {
  const s = q.toLowerCase();
  return CITY_LIST.filter((c) => c.city.toLowerCase().startsWith(s))
    .concat(CITY_LIST.filter((c) => !c.city.toLowerCase().startsWith(s) && c.city.toLowerCase().includes(s)))
    .slice(0, 8)
    .map((c) => ({ name: c.city, full: `${c.city}, ${c.state}`, city: c.city }));
}

export async function searchPlaces(env: Env, q: string): Promise<Place[]> {
  q = q.trim().slice(0, 80);
  if (q.length < 2) return [];
  const local = localPlaces(q);
  if (!env.OLA_MAPS_KEY) return local;
  try {
    const u = `https://api.olamaps.io/places/v1/autocomplete?input=${encodeURIComponent(q)}&api_key=${encodeURIComponent(env.OLA_MAPS_KEY)}`;
    const r = await fetch(u, { headers: { 'X-Request-Id': crypto.randomUUID() } });
    if (!r.ok) return local;
    const j = (await r.json()) as { predictions?: { description?: string; structured_formatting?: { main_text?: string } }[] };
    const out: Place[] = [];
    for (const p of j.predictions || []) {
      if (!p.description) continue;
      out.push({ name: p.structured_formatting?.main_text || p.description.split(',')[0], full: p.description, city: cityFrom(p.description) });
    }
    const exact = local.filter((l) => l.city.toLowerCase() === q.toLowerCase());
    return [...exact, ...out.filter((o) => !exact.some((e) => e.full === o.full))].slice(0, 10);
  } catch {
    return local;
  }
}

/** Current location → a place. Ola Maps when a key is set, otherwise OpenStreetMap. */
export async function reversePlace(env: Env, lat: number, lng: number): Promise<Place | null> {
  try {
    if (env.OLA_MAPS_KEY) {
      const u = `https://api.olamaps.io/places/v1/reverse-geocode?latlng=${lat},${lng}&api_key=${encodeURIComponent(env.OLA_MAPS_KEY)}`;
      const r = await fetch(u, { headers: { 'X-Request-Id': crypto.randomUUID() } });
      if (r.ok) {
        const j = (await r.json()) as { results?: { formatted_address?: string; name?: string }[] };
        const a = j.results?.[0]?.formatted_address;
        if (a) {
          const parts = a.split(',').map((x) => x.trim()).filter(Boolean);
          return { name: j.results![0].name || parts[0], full: parts.slice(0, 4).join(', '), city: cityFrom(a) };
        }
      }
    }
    const u = `https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=16&accept-language=en&lat=${lat}&lon=${lng}`;
    const r = await fetch(u, { headers: { 'User-Agent': 'HopHop carpool app (in-app help)' } });
    if (!r.ok) return null;
    const j = (await r.json()) as { address?: Record<string, string> };
    const ad = j.address || {};
    const area = ad.suburb || ad.neighbourhood || ad.quarter || ad.residential || ad.road || '';
    const rawCity = ad.city || ad.town || ad.village || ad.county || ad.state_district || '';
    const known = CITY_LIST.find((c) => c.city.toLowerCase() === rawCity.toLowerCase() || c.city.toLowerCase().startsWith(rawCity.toLowerCase() + ' '));
    const city = known?.city || rawCity;
    if (!city) return null;
    const name = area || city;
    return { name, full: [area, city, ad.state].filter(Boolean).join(', '), city };
  } catch {
    return null;
  }
}
