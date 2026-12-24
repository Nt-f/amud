// Opens URL in a fresh start of the app and waits for the app to take it.
// controls_tour.py serves these addresses.
const server = 'http://localhost:8765'
http.get(server + '/open?url=' + encodeURIComponent(URL))
let taken = false
for (let i = 0; i < 40 && !taken; i++) taken = http.get(server + '/taken').body === 'yes'
if (!taken) throw new Error('Amud did not start on ' + URL)
