import { useEffect, useState } from 'react';

export type Lang = 'en' | 'hi' | 'mr';
export const LANGS: { id: Lang; label: string }[] = [
  { id: 'en', label: 'English' },
  { id: 'hi', label: 'हिंदी' },
  { id: 'mr', label: 'मराठी' },
];

interface Item { title: string; text: string }
export interface SiteText {
  nav: { features: string; how: string; specs: string; faq: string; contact: string; login: string; demo: string };
  hero: { eyebrow: string; l1: string; l2: string; l3: string; lead: string; demo: string; dealer: string; pills: string[] };
  features: { eyebrow: string; title: string; items: Item[] };
  how: { eyebrow: string; title: string; steps: Item[]; example: string; working: string; field: string; passes: string; spacing: string };
  specs: { eyebrow: string; title: string; rows: [string, string][] };
  faq: { eyebrow: string; title: string; items: Item[] };
  contact: {
    eyebrow: string; title: string; lead: string; points: string[];
    name: string; mobile: string; email: string; village: string; interest: string;
    optDemo: string; optDealer: string; optSupport: string; message: string;
    send: string; sending: string; thanks: string; thanksText: string;
    errRequired: string; errOffline: string; errSend: string; whatsapp: string;
  };
  footer: string;
}

const en: SiteText = {
  nav: { features: 'Features', how: 'How it works', specs: 'Specifications', faq: 'FAQ', contact: 'Contact', login: 'Login', demo: 'Book a demo' },
  hero: {
    eyebrow: 'Field planning and simulation',
    l1: 'Straight lines.', l2: 'Every pass.', l3: 'Every acre.',
    lead: 'RT Smart Steer X1 PRO plans your field into perfectly spaced AB lines with headland turns, simulates each pass and reports the planned acres and time — built by ROBOTRAC for Indian farms.',
    demo: 'Book a field demo', dealer: 'Become a dealer',
    pills: ['Works with any implement width', 'Acres & hectares', 'Android tablet', 'Online dashboard'],
  },
  features: {
    eyebrow: 'Why X1 PRO', title: 'Everything the operator and the owner need',
    items: [
      { title: 'Straight AB lines', text: 'Set field length, width, implement and overlap — passes are laid out evenly from edge to edge.' },
      { title: 'Smart headland turns', text: 'U-turns or bulb turns chosen from your tractor’s turning radius, with a check that turns fit the headland.' },
      { title: 'Less overlap, less waste', text: 'Compare spacing and overlap before you start, so you can plan to use less seed, fertiliser and diesel.' },
      { title: 'Follow simulations online', text: 'Owners and dealers see each tablet’s simulated progress, speed and acres from any phone or computer.' },
      { title: 'Job reports', text: 'Each simulated job is saved with field size, passes, distance, area and time — ready to share on WhatsApp.' },
      { title: 'Licensed per tractor', text: 'Each kit is activated with its own licence key and linked to the owner and the dealer who installed it.' },
    ],
  },
  how: {
    eyebrow: 'How it works', title: 'From empty field to finished plan in four steps',
    steps: [
      { title: 'Enter the field', text: 'Length, width, headland and implement width — or load a saved field.' },
      { title: 'Generate the plan', text: 'Passes and headland turns are planned instantly, with acres and estimated time.' },
      { title: 'Run the simulation', text: 'Watch a virtual tractor cover the field pass by pass, at the speed you set.' },
      { title: 'Share the report', text: 'Simulated acres, distance and time are saved to the cloud and can be copied.' },
    ],
    example: 'Example plan · 100 × 60 m', working: 'SIMULATION', field: 'Field', passes: 'Passes', spacing: 'Spacing',
  },
  specs: {
    eyebrow: 'Specifications', title: 'Planning software',
    rows: [
      ['Vehicle control', 'None. The app does not steer or control a tractor'],
      ['Field pattern', 'Straight AB lines, back-and-forth'],
      ['Headland turns', 'U-turn or bulb (omega) turn, automatic from minimum turning radius'],
      ['Field size', 'Up to 5 km × 5 km, up to 2,000 passes'],
      ['Implement width', '0.3 m – 30 m, overlap 0 – 50 %'],
      ['Units', 'Metres, acres, hectares, km/h'],
      ['Display', 'Android phone or tablet, landscape, screen stays on'],
      ['Cloud', 'Simulation progress, saved fields, job reports, licences, dealer accounts'],
    ],
  },
  faq: {
    eyebrow: 'Questions', title: 'Frequently asked',
    items: [
      { title: 'Does it steer the tractor?', text: 'No. The app plans the field and simulates the work on screen. It does not steer or control a tractor.' },
      { title: 'Does it work without internet?', text: 'Yes. Planning and simulation run on the tablet. Internet is only needed for your account, saved fields and online reports.' },
      { title: 'Which tractors and implements can I plan for?', text: 'Any tractor and any implement width from 0.3 m to 30 m — rotavator, cultivator, seed drill, sprayer and more.' },
      { title: 'Can I see the results from home?', text: 'Yes. Sign in on the website with your phone to see each tablet’s simulated progress, acres and job reports.' },
      { title: 'What if I change the tablet?', text: 'Your dealer resets the licence key and you activate it again on the new tablet in a minute.' },
    ],
  },
  contact: {
    eyebrow: 'Contact', title: 'See a plan for your own field',
    lead: 'Leave your number and our team will call you to arrange a demo, dealer partnership or support.',
    points: ['Free demonstration on your own field', 'Dealer and service partnerships across India', 'Installation, training and support for every kit'],
    name: 'Name', mobile: 'Mobile', email: 'Email', village: 'Village / City', interest: 'I am interested in',
    optDemo: 'A field demo', optDealer: 'Becoming a dealer', optSupport: 'Support for my kit', message: 'Message',
    send: 'Send enquiry', sending: 'Sending…', thanks: 'Thank you!', thanksText: 'We have your details and will call you soon.',
    errRequired: 'Please enter your name and a valid mobile number.',
    errOffline: 'Online form is not active yet — please call or email us.',
    errSend: 'Could not send. Please check your connection and try again.',
    whatsapp: 'Chat on WhatsApp',
  },
  footer: 'Owner & dealer login',
};

const hi: SiteText = {
  nav: { features: 'विशेषताएँ', how: 'कैसे काम करता है', specs: 'विवरण', faq: 'सवाल', contact: 'संपर्क', login: 'लॉगिन', demo: 'डेमो बुक करें' },
  hero: {
    eyebrow: 'खेत की प्लानिंग और सिमुलेशन',
    l1: 'सीधी लाइनें।', l2: 'हर पास।', l3: 'हर एकड़।',
    lead: 'RT Smart Steer X1 PRO आपके खेत को बराबर दूरी वाली AB लाइनों और हेडलैंड मोड़ों में बाँटता है, हर पास का सिमुलेशन दिखाता है और एकड़ व समय की रिपोर्ट देता है — ROBOTRAC द्वारा भारतीय खेतों के लिए।',
    demo: 'खेत पर डेमो बुक करें', dealer: 'डीलर बनें',
    pills: ['हर चौड़ाई के औज़ार के साथ', 'एकड़ और हेक्टेयर', 'एंड्रॉइड टैबलेट', 'ऑनलाइन डैशबोर्ड'],
  },
  features: {
    eyebrow: 'X1 PRO क्यों', title: 'ड्राइवर और मालिक — दोनों के लिए सब कुछ',
    items: [
      { title: 'सीधी AB लाइनें', text: 'खेत की लंबाई, चौड़ाई, औज़ार और ओवरलैप डालें — पास किनारे से किनारे तक बराबर बिछ जाते हैं।' },
      { title: 'स्मार्ट हेडलैंड मोड़', text: 'ट्रैक्टर के टर्निंग रेडियस के अनुसार U-टर्न या बल्ब टर्न, और जाँच कि मोड़ हेडलैंड में आ जाए।' },
      { title: 'कम ओवरलैप, कम बर्बादी', text: 'काम शुरू करने से पहले दूरी और ओवरलैप की तुलना करें, ताकि बीज, खाद और डीज़ल कम लगाने की योजना बना सकें।' },
      { title: 'सिमुलेशन ऑनलाइन देखें', text: 'मालिक और डीलर किसी भी फ़ोन या कंप्यूटर से हर टैबलेट के सिमुलेशन की प्रगति, स्पीड और एकड़ देख सकते हैं।' },
      { title: 'काम की रिपोर्ट', text: 'हर सिमुलेशन खेत के आकार, पास, दूरी, एकड़ और समय के साथ सेव होता है — WhatsApp पर भेजने के लिए तैयार।' },
      { title: 'हर ट्रैक्टर का लाइसेंस', text: 'हर किट अपनी लाइसेंस की से चालू होती है और मालिक व डीलर से जुड़ी रहती है।' },
    ],
  },
  how: {
    eyebrow: 'कैसे काम करता है', title: 'खाली खेत से पूरा प्लान — चार कदम में',
    steps: [
      { title: 'खेत डालें', text: 'लंबाई, चौड़ाई, हेडलैंड और औज़ार की चौड़ाई — या सेव किया खेत खोलें।' },
      { title: 'प्लान बनाएँ', text: 'पास और हेडलैंड मोड़ तुरंत तैयार, एकड़ और अनुमानित समय के साथ।' },
      { title: 'सिमुलेशन चलाएँ', text: 'अपनी चुनी हुई स्पीड पर वर्चुअल ट्रैक्टर को एक-एक पास करके खेत पूरा करते देखें।' },
      { title: 'रिपोर्ट भेजें', text: 'सिमुलेशन के एकड़, दूरी और समय क्लाउड में सेव होते हैं और कॉपी किए जा सकते हैं।' },
    ],
    example: 'उदाहरण प्लान · 100 × 60 मी', working: 'सिमुलेशन', field: 'खेत', passes: 'पास', spacing: 'दूरी',
  },
  specs: {
    eyebrow: 'विवरण', title: 'प्लानिंग सॉफ़्टवेयर',
    rows: [
      ['वाहन नियंत्रण', 'नहीं। ऐप ट्रैक्टर को चलाता या मोड़ता नहीं है'],
      ['खेत का पैटर्न', 'सीधी AB लाइनें, आगे-पीछे'],
      ['हेडलैंड मोड़', 'U-टर्न या बल्ब (ओमेगा) टर्न, टर्निंग रेडियस से अपने-आप'],
      ['खेत का आकार', '5 किमी × 5 किमी तक, 2,000 पास तक'],
      ['औज़ार की चौड़ाई', '0.3 मी – 30 मी, ओवरलैप 0 – 50 %'],
      ['इकाइयाँ', 'मीटर, एकड़, हेक्टेयर, किमी/घंटा'],
      ['स्क्रीन', 'एंड्रॉइड फ़ोन या टैबलेट, स्क्रीन चालू रहती है'],
      ['क्लाउड', 'सिमुलेशन की प्रगति, सेव खेत, रिपोर्ट, लाइसेंस, डीलर अकाउंट'],
    ],
  },
  faq: {
    eyebrow: 'सवाल', title: 'अक्सर पूछे जाने वाले सवाल',
    items: [
      { title: 'क्या यह ट्रैक्टर को चलाता है?', text: 'नहीं। ऐप खेत की प्लानिंग करता है और स्क्रीन पर काम का सिमुलेशन दिखाता है। यह ट्रैक्टर को चलाता या मोड़ता नहीं है।' },
      { title: 'क्या बिना इंटरनेट चलता है?', text: 'हाँ। प्लानिंग और सिमुलेशन टैबलेट पर चलते हैं। इंटरनेट सिर्फ़ अकाउंट, क्लाउड में सेव खेत और ऑनलाइन रिपोर्ट के लिए चाहिए।' },
      { title: 'किन ट्रैक्टरों और औज़ारों के लिए प्लान बना सकते हैं?', text: 'कोई भी ट्रैक्टर और 0.3 मी से 30 मी तक का कोई भी औज़ार — रोटावेटर, कल्टीवेटर, सीड ड्रिल, स्प्रेयर आदि।' },
      { title: 'क्या घर से नतीजे देख सकते हैं?', text: 'हाँ। फ़ोन से वेबसाइट पर लॉगिन करें और हर टैबलेट के सिमुलेशन की प्रगति, एकड़ और रिपोर्ट देखें।' },
      { title: 'टैबलेट बदलने पर क्या होगा?', text: 'डीलर लाइसेंस की रीसेट करेगा और आप नए टैबलेट पर एक मिनट में फिर से चालू कर लेंगे।' },
    ],
  },
  contact: {
    eyebrow: 'संपर्क', title: 'अपने खेत का प्लान देखें',
    lead: 'अपना नंबर छोड़ें — हमारी टीम डेमो, डीलरशिप या सहायता के लिए आपको कॉल करेगी।',
    points: ['आपके अपने खेत पर मुफ़्त डेमो', 'पूरे भारत में डीलर और सर्विस पार्टनरशिप', 'हर किट के लिए इंस्टॉलेशन, ट्रेनिंग और सहायता'],
    name: 'नाम', mobile: 'मोबाइल', email: 'ईमेल', village: 'गाँव / शहर', interest: 'मुझे चाहिए',
    optDemo: 'खेत पर डेमो', optDealer: 'डीलर बनना', optSupport: 'मेरी किट के लिए सहायता', message: 'संदेश',
    send: 'भेजें', sending: 'भेजा जा रहा है…', thanks: 'धन्यवाद!', thanksText: 'हमें आपकी जानकारी मिल गई है, हम जल्द कॉल करेंगे।',
    errRequired: 'कृपया नाम और सही मोबाइल नंबर डालें।',
    errOffline: 'ऑनलाइन फ़ॉर्म अभी चालू नहीं है — कृपया कॉल या ईमेल करें।',
    errSend: 'भेजा नहीं जा सका। इंटरनेट जाँचें और फिर से कोशिश करें।',
    whatsapp: 'WhatsApp पर बात करें',
  },
  footer: 'मालिक और डीलर लॉगिन',
};

const mr: SiteText = {
  nav: { features: 'वैशिष्ट्ये', how: 'कसे काम करते', specs: 'तपशील', faq: 'प्रश्न', contact: 'संपर्क', login: 'लॉगिन', demo: 'डेमो बुक करा' },
  hero: {
    eyebrow: 'शेताचे नियोजन आणि सिम्युलेशन',
    l1: 'सरळ ओळी.', l2: 'प्रत्येक पास.', l3: 'प्रत्येक एकर.',
    lead: 'RT Smart Steer X1 PRO तुमच्या शेताची समान अंतरावरील AB ओळी आणि हेडलँड वळणांमध्ये आखणी करते, प्रत्येक पासचे सिम्युलेशन दाखवते आणि एकर व वेळेचा अहवाल देते — ROBOTRAC कडून भारतीय शेतीसाठी.',
    demo: 'शेतावर डेमो बुक करा', dealer: 'डीलर व्हा',
    pills: ['कोणत्याही रुंदीच्या अवजारासोबत', 'एकर आणि हेक्टर', 'अँड्रॉइड टॅबलेट', 'ऑनलाइन डॅशबोर्ड'],
  },
  features: {
    eyebrow: 'X1 PRO का', title: 'चालक आणि मालक — दोघांसाठी सर्व काही',
    items: [
      { title: 'सरळ AB ओळी', text: 'शेताची लांबी, रुंदी, अवजार आणि ओव्हरलॅप टाका — पास कडेपासून कडेपर्यंत समान अंतरावर आखले जातात.' },
      { title: 'स्मार्ट हेडलँड वळणे', text: 'ट्रॅक्टरच्या वळण त्रिज्येनुसार U-टर्न किंवा बल्ब टर्न, आणि वळण हेडलँडमध्ये बसते का याची तपासणी.' },
      { title: 'कमी ओव्हरलॅप, कमी नासाडी', text: 'काम सुरू करण्यापूर्वी अंतर आणि ओव्हरलॅपची तुलना करा, म्हणजे बियाणे, खत आणि डिझेल कमी वापरण्याचे नियोजन करता येईल.' },
      { title: 'सिम्युलेशन ऑनलाइन पहा', text: 'मालक आणि डीलर कोणत्याही फोन किंवा संगणकावरून प्रत्येक टॅबलेटवरील सिम्युलेशनची प्रगती, वेग आणि एकर पाहू शकतात.' },
      { title: 'कामाचे अहवाल', text: 'प्रत्येक सिम्युलेशन शेताचा आकार, पास, अंतर, एकर आणि वेळेसह जतन होते — WhatsApp वर पाठवण्यासाठी तयार.' },
      { title: 'प्रत्येक ट्रॅक्टरला परवाना', text: 'प्रत्येक किट स्वतःच्या लायसन्स कीने सुरू होते आणि मालक व डीलरशी जोडलेली राहते.' },
    ],
  },
  how: {
    eyebrow: 'कसे काम करते', title: 'रिकाम्या शेतापासून पूर्ण आराखड्यापर्यंत — चार टप्प्यांत',
    steps: [
      { title: 'शेत टाका', text: 'लांबी, रुंदी, हेडलँड आणि अवजाराची रुंदी — किंवा जतन केलेले शेत उघडा.' },
      { title: 'आराखडा तयार करा', text: 'पास आणि हेडलँड वळणे लगेच तयार, एकर आणि अंदाजे वेळेसह.' },
      { title: 'सिम्युलेशन चालवा', text: 'तुम्ही निवडलेल्या वेगाने व्हर्च्युअल ट्रॅक्टर एकेक पास करत शेत पूर्ण करताना पहा.' },
      { title: 'अहवाल पाठवा', text: 'सिम्युलेशनचे एकर, अंतर आणि वेळ क्लाउडमध्ये जतन होतात आणि कॉपी करता येतात.' },
    ],
    example: 'उदाहरण आराखडा · 100 × 60 मी', working: 'सिम्युलेशन', field: 'शेत', passes: 'पास', spacing: 'अंतर',
  },
  specs: {
    eyebrow: 'तपशील', title: 'नियोजन सॉफ्टवेअर',
    rows: [
      ['वाहन नियंत्रण', 'नाही. ॲप ट्रॅक्टर चालवत किंवा वळवत नाही'],
      ['शेताची पद्धत', 'सरळ AB ओळी, पुढे-मागे'],
      ['हेडलँड वळणे', 'U-टर्न किंवा बल्ब (ओमेगा) टर्न, वळण त्रिज्येनुसार आपोआप'],
      ['शेताचा आकार', '5 किमी × 5 किमी पर्यंत, 2,000 पास पर्यंत'],
      ['अवजाराची रुंदी', '0.3 मी – 30 मी, ओव्हरलॅप 0 – 50 %'],
      ['एकके', 'मीटर, एकर, हेक्टर, किमी/तास'],
      ['स्क्रीन', 'अँड्रॉइड फोन किंवा टॅबलेट, स्क्रीन चालू राहते'],
      ['क्लाउड', 'सिम्युलेशनची प्रगती, जतन शेते, अहवाल, लायसन्स, डीलर खाती'],
    ],
  },
  faq: {
    eyebrow: 'प्रश्न', title: 'नेहमी विचारले जाणारे प्रश्न',
    items: [
      { title: 'हे ट्रॅक्टर चालवते का?', text: 'नाही. ॲप शेताचे नियोजन करते आणि स्क्रीनवर कामाचे सिम्युलेशन दाखवते. ते ट्रॅक्टर चालवत किंवा वळवत नाही.' },
      { title: 'इंटरनेटशिवाय चालते का?', text: 'हो. नियोजन आणि सिम्युलेशन टॅबलेटवर चालतात. इंटरनेट फक्त खाते, क्लाउडमध्ये जतन केलेली शेते आणि ऑनलाइन अहवालांसाठी लागते.' },
      { title: 'कोणत्या ट्रॅक्टर आणि अवजारांसाठी नियोजन करता येते?', text: 'कोणताही ट्रॅक्टर आणि 0.3 मी ते 30 मी रुंदीचे कोणतेही अवजार — रोटाव्हेटर, कल्टीव्हेटर, सीड ड्रिल, फवारणी यंत्र इ.' },
      { title: 'घरून निकाल पाहता येतात का?', text: 'हो. फोनवरून वेबसाइटवर लॉगिन करा आणि प्रत्येक टॅबलेटवरील सिम्युलेशनची प्रगती, एकर आणि अहवाल पहा.' },
      { title: 'टॅबलेट बदलला तर?', text: 'डीलर लायसन्स की रीसेट करेल आणि तुम्ही नवीन टॅबलेटवर एका मिनिटात पुन्हा सुरू कराल.' },
    ],
  },
  contact: {
    eyebrow: 'संपर्क', title: 'तुमच्या शेताचा आराखडा पहा',
    lead: 'तुमचा नंबर द्या — आमची टीम डेमो, डीलरशिप किंवा मदतीसाठी तुम्हाला कॉल करेल.',
    points: ['तुमच्या स्वतःच्या शेतावर मोफत डेमो', 'संपूर्ण भारतात डीलर आणि सर्व्हिस भागीदारी', 'प्रत्येक किटसाठी बसवणी, प्रशिक्षण आणि मदत'],
    name: 'नाव', mobile: 'मोबाइल', email: 'ईमेल', village: 'गाव / शहर', interest: 'मला हवे आहे',
    optDemo: 'शेतावर डेमो', optDealer: 'डीलर होणे', optSupport: 'माझ्या किटसाठी मदत', message: 'संदेश',
    send: 'पाठवा', sending: 'पाठवत आहे…', thanks: 'धन्यवाद!', thanksText: 'तुमची माहिती मिळाली आहे, आम्ही लवकरच कॉल करू.',
    errRequired: 'कृपया नाव आणि योग्य मोबाइल नंबर टाका.',
    errOffline: 'ऑनलाइन फॉर्म अजून सुरू नाही — कृपया कॉल किंवा ईमेल करा.',
    errSend: 'पाठवता आले नाही. इंटरनेट तपासा आणि पुन्हा प्रयत्न करा.',
    whatsapp: 'WhatsApp वर बोला',
  },
  footer: 'मालक आणि डीलर लॉगिन',
};

export const TEXT: Record<Lang, SiteText> = { en, hi, mr };

function initialLang(): Lang {
  try {
    const saved = localStorage.getItem('lang');
    if (saved === 'en' || saved === 'hi' || saved === 'mr') return saved;
  } catch {
    /* storage unavailable */
  }
  const nav = (navigator.language || '').toLowerCase();
  if (nav.startsWith('mr')) return 'mr';
  if (nav.startsWith('hi')) return 'hi';
  return 'en';
}

export function useLang(): [Lang, (l: Lang) => void] {
  const [lang, setLang] = useState<Lang>(initialLang);
  useEffect(() => {
    document.documentElement.lang = lang;
    try {
      localStorage.setItem('lang', lang);
    } catch {
      /* ignore */
    }
  }, [lang]);
  return [lang, setLang];
}
