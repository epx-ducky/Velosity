// Feines Rauschen unter einer Helligkeitsstufe: Der dunkle Verlauf am Himmel zeigt sonst auf der Brille breite Streifen
vec3 grain(vec3 c, vec2 p) { return c + (fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0; }
