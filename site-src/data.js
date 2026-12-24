// Sample items and dates, shared by the printed pages, the tiles and the words.
export const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const now = new Date();
export const today = { y: now.getFullYear(), m: now.getMonth(), d: now.getDate() };
export const month = (n) => { const d = new Date(today.y, today.m + n, 1); return { y: d.getFullYear(), m: d.getMonth(), days: new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate(), lead: (d.getDay() + 6) % 7 }; };

// `month` limits yearly items to one calendar month (0 is January).
export const ITEMS = [
  { name: "House rent", price: 18000, day: 2, colour: "#1F4D40", icon: "M4 11 12 4l8 7v8a1 1 0 0 1-1 1h-4v-6H9v6H5a1 1 0 0 1-1-1z" },
  { name: "Broadband", price: 999, day: 6, colour: "#1D4F91", icon: "M3 9.500a13 13 0 0 1 18 0M6.500 13a8 8 0 0 1 11 0M10 16.500a3 3 0 0 1 4 0M12 19.800h.01" },
  { name: "Domain name", price: 1099, day: 14, month: 0, colour: "#0B6A6C", icon: "M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16zM4 12h16M12 4c3 3 3 13 0 16M12 4c-3 3-3 13 0 16" },
  { name: "Gym", price: 1500, day: 18, colour: "#D4551C", icon: "M7 7v10M4 9.500v5M17 7v10M20 9.500v5M7 12h10" },
  { name: "Electricity", price: 1640, day: 21, colour: "#D99A1C", icon: "M13 3 5.500 13.500H12L11 21l7.500-10.500H12z" },
  { name: "Music", price: 119, day: 24, colour: "#A3245F", icon: "M9 18V6l10-2v12M9 18a2.500 2.500 0 1 1-5 0 2.500 2.500 0 0 1 5 0zM19 16a2.500 2.500 0 1 1-5 0 2.500 2.500 0 0 1 5 0z" },
  { name: "Car insurance", price: 14200, day: 9, month: 2, colour: "#7A1F2B", icon: "M12 3.500 19 6v5.500c0 4.500-3 7.500-7 9-4-1.500-7-4.500-7-9V6zM9 12l2.200 2.200L15.200 10" },
  { name: "Phone plan", price: 349, day: 28, colour: "#4B3A9B", icon: "M8 3h8a1.500 1.500 0 0 1 1.500 1.500v15A1.500 1.500 0 0 1 16 21H8a1.500 1.500 0 0 1-1.500-1.500v-15A1.500 1.500 0 0 1 8 3zM11 18h2" },
];
export const isDue = (item, n) => item.month === undefined || item.month === month(n).m;
export const total = (n) => ITEMS.filter((i) => isDue(i, n)).reduce((a, i) => a + i.price, 0);
export const money = (n) => "₹" + Math.round(n).toLocaleString("en-IN");
