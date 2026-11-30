"""The text of the HostelMate user guide PDF, in English and Bangla.

tool/build_guide.py turns this into website/guide/*.pdf, about 10 pages
each. Keep it in step with lib/screens/guide_screen.dart, the guide inside
the app.

In the text, {b:...} is a button or a name in the app (green), {g:...} is
a change (gold) and {r:...} is a deletion or an amount to pay (red), the
same colours the app uses. Button names stay in English in the Bangla
text, so they match what people see on screen.

CHAPTERS hold the how-to: each block is a few steps beside one or two
screenshots from tool/guide/shots/. TROUBLE holds every problem a member
or admin may meet, grouped, each with its fix.
"""

VERSION = '2.0.0'


def T(en, bn):
    return {'en': en, 'bn': bn}


TEXT = {
    'en': {
        'file': 'HostelMate-Guide.pdf',
        'title': 'HostelMate User Guide',
        'subtitle': 'Meals, expenses and the monthly balance for a shared hostel, step by step, with a fix for every common problem.',
        'edition': 'Version {v} · December 2026',
        'web': 'hostelmate.web.app',
        'contents': 'Contents',
        'chapter': 'Chapter',
        'tip': 'Tip',
        'admins': 'Admins Only',
        'example': 'Worked Example',
        'start': 'Where to Start',
        'paths': [
            ('New Member', 'Chapters 1, 2 and 3: join your hostel, add your meals and add what you buy.'),
            ('Month End', 'Chapter 4: the meal rate, {r:Pay} and {b:Get}, and the Total Calculation.'),
            ('Admin', 'Also chapter 5: members, permissions, balance options and the month lock.'),
            ('Something Wrong?', 'Chapter 6 lists every common problem with its fix.'),
        ],
        'legend': 'In this guide, {b:green} is a button or a name in the app, {g:gold} is a change and {r:red} is a deletion or an amount to pay.',
        'trouble': 'Problems and Fixes',
        'trouble_lead': 'Find your problem below. Each answer says what is happening and what to tap.',
        'help_title': 'Still Stuck?',
        'help_text': 'Open {b:Profile → HostelMate Guide} in the app, or {b:Profile → App and Developer → Request a Feature} to message the developer. The web version is at hostelmate.web.app/app with the same account.',
    },
    'bn': {
        'file': 'HostelMate-Guide-Bangla.pdf',
        'title': 'HostelMate ব্যবহার নির্দেশিকা',
        'subtitle': 'মেস বা হোস্টেলের মিল, খরচ আর মাসের হিসাব, ধাপে ধাপে। সাথে সাধারণ সব সমস্যার সমাধান।',
        'edition': 'ভার্সন {v} · ডিসেম্বর ২০২৬',
        'web': 'hostelmate.web.app',
        'contents': 'সূচিপত্র',
        'chapter': 'অধ্যায়',
        'tip': 'টিপস',
        'admins': 'শুধু অ্যাডমিনদের জন্য',
        'example': 'উদাহরণ',
        'start': 'কোথা থেকে শুরু করবেন',
        'paths': [
            ('নতুন সদস্য', 'অধ্যায় ১, ২ আর ৩: হোস্টেলে যোগ দেওয়া, নিজের মিল দেওয়া আর বাজারের খরচ লেখা।'),
            ('মাস শেষে', 'অধ্যায় ৪: মিল রেট, {r:Pay} আর {b:Get}, আর Total Calculation।'),
            ('অ্যাডমিন', 'এর সাথে অধ্যায় ৫: সদস্য, অনুমতি, হিসাবের অপশন আর মাস লক।'),
            ('কোনো সমস্যা?', 'অধ্যায় ৬-এ সাধারণ সব সমস্যা আর তার সমাধান আছে।'),
        ],
        'legend': 'এই নির্দেশিকায় {b:সবুজ} মানে অ্যাপের একটি বাটন বা নাম, {g:সোনালি} মানে পরিবর্তন, আর {r:লাল} মানে মুছে ফেলা বা যে টাকা দিতে হবে।',
        'trouble': 'সমস্যা ও সমাধান',
        'trouble_lead': 'নিচে আপনার সমস্যাটি খুঁজুন। প্রতিটি উত্তরে আছে কী হচ্ছে আর কোথায় চাপতে হবে।',
        'help_title': 'এখনও সমস্যা হচ্ছে?',
        'help_text': 'অ্যাপে {b:Profile → HostelMate Guide} খুলুন, অথবা ডেভেলপারকে বার্তা পাঠাতে {b:Profile → App and Developer → Request a Feature} চাপুন। একই অ্যাকাউন্ট দিয়ে ওয়েব ভার্সন চালাতে hostelmate.web.app/app খুলুন।',
    },
}


CHAPTERS = [
    {
        'title': T('Getting Started', 'শুরু করা'),
        'intro': T('Create your account, then start a hostel as its admin or join one with a code.',
                   'অ্যাকাউন্ট খুলুন, তারপর নতুন হোস্টেল তৈরি করে অ্যাডমিন হোন অথবা কোড দিয়ে যোগ দিন।'),
        'blocks': [
            {
                'shots': ['signup', 'details'],
                'steps': [
                    (T('Create an Account', 'অ্যাকাউন্ট খুলুন'),
                     T('Tap {b:Create New Account}. Enter your full name (the name your hostel knows you by), email, phone and a password with 6+ characters, a capital and a small letter, a number and a symbol. Tap {b:Create Account}.',
                       '{b:Create New Account} চাপুন। পুরো নাম (হোস্টেলে যে নামে চেনে), ইমেইল, ফোন আর একটি পাসওয়ার্ড দিন: কমপক্ষে ৬ অক্ষর, একটি বড় ও একটি ছোট হাতের অক্ষর, একটি সংখ্যা আর একটি চিহ্ন। তারপর {b:Create Account} চাপুন।')),
                    (T('Verify Your Email', 'ইমেইল ভেরিফাই করুন'),
                     T('Open the link HostelMate emails you (check Spam too). The app moves on by itself, or tap {b:I Have Verified My Email}.',
                       'ইমেইলে আসা লিংকটি খুলুন (Spam-এও দেখুন)। অ্যাপ নিজেই এগিয়ে যাবে, না গেলে {b:I Have Verified My Email} চাপুন।')),
                    (T('Start a Hostel', 'নতুন হোস্টেল তৈরি'),
                     T('Tap {b:Create a Hostel}, enter its name (it cannot be changed later) and tap {b:Create Hostel}. You become its admin. Share the {b:Hostel Code} from {b:Hostel Details} with your members.',
                       '{b:Create a Hostel} চাপুন, নাম লিখুন (পরে বদলানো যায় না) আর {b:Create Hostel} চাপুন। আপনি অ্যাডমিন হবেন। {b:Hostel Details} থেকে {b:Hostel Code} কপি করে সদস্যদের পাঠান।')),
                    (T('Join a Hostel', 'হোস্টেলে যোগ দিন'),
                     T('Get the {b:Hostel Code} from your admin. Tap {b:Join a Hostel}, enter it, check the hostel\'s name and tap {b:Join Hostel}.',
                       'অ্যাডমিনের কাছ থেকে {b:Hostel Code} নিন। {b:Join a Hostel} চাপুন, কোড লিখুন, হোস্টেলের নাম মিলিয়ে {b:Join Hostel} চাপুন।')),
                    (T('Activation', 'অ্যাক্টিভেশন'),
                     T('A new hostel is free for 7 days. Then an admin opens {b:Hostel Details → Activation}, enters a voucher code and taps {b:Apply Voucher}. The code {b:HOSTELMATE} gives 30 more days.',
                       'নতুন হোস্টেল প্রথম ৭ দিন ফ্রি। এরপর অ্যাডমিন {b:Hostel Details → Activation} খুলে ভাউচার কোড দিয়ে {b:Apply Voucher} চাপবেন। {b:HOSTELMATE} কোড দিলে আরও ৩০ দিন পাবেন।')),
                ],
            },
        ],
    },
    {
        'title': T('Adding Meals', 'মিল যোগ করা'),
        'intro': T('Each member adds their own meals. A meal plan fills in the days you forget.',
                   'প্রত্যেক সদস্য নিজের মিল নিজে দেন। মিল প্ল্যান থাকলে ভুলে যাওয়া দিনও হিসাবে আসে।'),
        'blocks': [
            {
                'shots': ['meal_entry', 'meals'],
                'steps': [
                    (T('Add a Meal', 'মিল দিন'),
                     T('On {b:Home}, tap {b:+} on {b:Meals}. Set lunch and dinner with {b:−} and {b:+}, guests included, pick the day and tap {b:Save}. Admins can choose any member in {b:Meal For}.',
                       '{b:Home}-এ {b:Meals}-এর {b:+} চাপুন। {b:−} আর {b:+} দিয়ে দুপুর ও রাতের মিল দিন (অতিথিসহ), দিন বেছে {b:Save} চাপুন। অ্যাডমিন {b:Meal For}-এ যে কাউকে বেছে নিতে পারেন।')),
                    (T('Meal Plan and Auto', 'মিল প্ল্যান আর Auto'),
                     T('Open {b:Meal Plan} and set what you usually eat from a date. Days you leave empty count from it and show {b:Auto}. Going home? Tap {b:Add Period} and set those days to no meals.',
                       '{b:Meal Plan} খুলে কোন তারিখ থেকে সাধারণত কয়টি মিল খান তা দিন। যে দিনে মিল দেবেন না, সেগুলো প্ল্যান থেকে হিসাব হয় আর {b:Auto} দেখায়। বাড়ি যাচ্ছেন? {b:Add Period} চেপে ঐ দিনগুলোতে মিল শূন্য করুন।')),
                    (T('Meal Times', 'মিলের সময়'),
                     T('Today\'s lunch counts from 11 AM and dinner from 3 PM. Before that they are grey and you can still change them.',
                       'আজকের দুপুরের মিল সকাল ১১টা আর রাতের মিল বিকেল ৩টা থেকে হিসাবে আসে। তার আগে ধূসর থাকে, বদলানো যায়।')),
                    (T('The Meals Page', 'Meals পেজ'),
                     T('Green days have meals; tap one to see who ate. Tap {b:My Meals} or {b:Total Meals} for monthly totals. Tap a row with a pencil to change it; it is then marked {g:Edited}.',
                       'সবুজ দিনে মিল আছে, চাপলে কে খেয়েছে দেখবেন। মাসের মোট দেখতে {b:My Meals} বা {b:Total Meals} চাপুন। পেন্সিল থাকা সারিতে চেপে বদলান, তখন {g:Edited} লেখা থাকে।')),
                    (T('Meal Off', 'মিল বন্ধ'),
                     T('When the chef is away, an admin taps {b:Chef} in the meal form and turns lunch or dinner {r:Off} for everyone that day.',
                       'বাবুর্চি না থাকলে অ্যাডমিন মিল ফর্মে {b:Chef} চেপে সেদিন সবার দুপুর বা রাতের মিল {r:Off} করতে পারেন।')),
                ],
            },
        ],
    },
    {
        'title': T('Expenses', 'খরচ'),
        'intro': T('Record what you buy for the kitchen. It counts as money you paid.',
                   'রান্নাঘরের জন্য যা কেনেন তা লিখুন। এটি আপনার দেওয়া টাকা হিসেবে ধরা হয়।'),
        'blocks': [
            {
                'shots': ['expense_itemwise', 'expenses'],
                'steps': [
                    (T('Add an Expense', 'খরচ লিখুন'),
                     T('On {b:Home}, tap {b:+} on {b:Expenses}. Check {b:Paid By}, pick the day and tap {b:Save}. Admins can record for any member.',
                       '{b:Home}-এ {b:Expenses}-এর {b:+} চাপুন। {b:Paid By} ঠিক আছে কি না দেখুন, দিন বেছে {b:Save} চাপুন। অ্যাডমিন যেকোনো সদস্যের নামে লিখতে পারেন।')),
                    (T('Simple or Itemwise', 'Simple নাকি Itemwise'),
                     T('{b:Simple} is one name and amount, such as "Bazar ৳1240". {b:Itemwise} lists each item with quantity and price; tap {b:Add Item} for more rows and the total adds itself.',
                       '{b:Simple} মানে একটি নাম আর টাকা, যেমন "Bazar ৳1240"। {b:Itemwise}-এ প্রতিটি জিনিস, পরিমাণ আর দাম আলাদা; আরও সারির জন্য {b:Add Item} চাপুন, মোট নিজেই যোগ হবে।')),
                    (T('The Expenses Page', 'Expenses পেজ'),
                     T('Green days have expenses; tap one to see its items. {b:My Expenses} is what you paid, {b:Total Expenses} is everyone.',
                       'সবুজ দিনে খরচ আছে, চাপলে জিনিসগুলো দেখবেন। {b:My Expenses} আপনার, {b:Total Expenses} সবার।')),
                    (T('Change or Delete', 'বদলানো বা মোছা'),
                     T('Tap your own expense to change it ({g:Edited}). Only admins can {r:delete} one, from the ⋮ menu.',
                       'নিজের খরচে চেপে বদলাতে পারবেন ({g:Edited})। মুছে ফেলা ({r:delete}) শুধু অ্যাডমিন পারেন, ⋮ মেনু থেকে।')),
                ],
            },
        ],
    },
    {
        'title': T('Reading the Balance', 'হিসাব বোঝা'),
        'intro': T('The Balance page works out the meal rate and what each member pays or gets back.',
                   'Balance পেজে মিল রেট আর কে কত দেবেন বা ফেরত পাবেন তা হিসাব হয়।'),
        'blocks': [
            {
                'shots': ['balance_top', 'balance_row'],
                'steps': [
                    (T('Meal Rate', 'মিল রেট'),
                     T('All expenses plus the shop due, divided by all meals. Use the arrows at the top to see last month.',
                       'সব খরচ আর দোকানের বাকি যোগ করে মোট মিল দিয়ে ভাগ। উপরের তীর দিয়ে আগের মাস দেখা যায়।')),
                    (T('Pay or Get', 'Pay নাকি Get'),
                     T('Under {b:Meal Cost}: what you paid minus your meals × the meal rate. {r:Pay} is what you still owe; {b:Get} is what you get back. Tap your name to see the working.',
                       '{b:Meal Cost}-এ: আপনি যা দিয়েছেন, তা থেকে (আপনার মিল × মিল রেট) বাদ। {r:Pay} মানে আরও দিতে হবে, {b:Get} মানে ফেরত পাবেন। হিসাব দেখতে নিজের নামে চাপুন।')),
                    (T('Rental and Extra Cost', 'Rental আর Extra Cost'),
                     T('{b:Rental Cost} is each member\'s rent plus shared bills split equally, repeated each month. {b:Extra Cost} is a one-off item split equally; the buyer gets it back.',
                       '{b:Rental Cost} মানে প্রত্যেকের ভাড়া আর সমান ভাগের বিল, প্রতি মাসে থাকে। {b:Extra Cost} মানে একবার কেনা জিনিস, সমান ভাগ হয়, যিনি কিনেছেন তিনি ফেরত পান।')),
                    (T('Total Calculation', 'Total Calculation'),
                     T('Meals, rental and extra in one figure per member: the amount to settle. Tap the share icon and {b:Share as Picture} to post it in your WhatsApp group.',
                       'মিল, ভাড়া আর এক্সট্রা মিলিয়ে প্রত্যেকের একটি মোট: মাস শেষে এটাই মেটাতে হবে। শেয়ার চিহ্নে চেপে {b:Share as Picture} দিয়ে WhatsApp গ্রুপে পাঠান।')),
                ],
                'example': 'meal',
            },
        ],
    },
    {
        'title': T('For Admins', 'অ্যাডমিনদের জন্য'),
        'intro': T('Hostel Details holds the members; Admin Settings holds the rules.',
                   'Hostel Details-এ সদস্যরা, আর Admin Settings-এ হোস্টেলের নিয়ম।'),
        'blocks': [
            {
                'shots': ['admin', 'account_meals'],
                'admin': True,
                'steps': [
                    (T('Members', 'সদস্য'),
                     T('{b:Member Settings}: {b:Allow New Members}, {b:Add Member Without App} for someone without a phone, and {b:Duty Roster}. Tap a member in {b:Hostel Details → Members} to make them admin or remove them.',
                       '{b:Member Settings}: {b:Allow New Members}, যার ফোন নেই তার জন্য {b:Add Member Without App}, আর {b:Duty Roster}। কাউকে অ্যাডমিন বানাতে বা বাদ দিতে {b:Hostel Details → Members}-এ তার নামে চাপুন।')),
                    (T('Permissions', 'অনুমতি'),
                     T('{b:Member Permissions}: whether members can {b:Add Meals}, {b:Add Expenses} and {b:Edit Their Entries}. To let one member fix past days, tap them and choose {b:Allow Past Meal Edits for 1 Day}.',
                       '{b:Member Permissions}: সদস্যরা {b:Add Meals}, {b:Add Expenses} আর {b:Edit Their Entries} পারবেন কি না। কাউকে আগের দিন ঠিক করতে দিতে তার নামে চেপে {b:Allow Past Meal Edits for 1 Day} দিন।')),
                    (T('Balance Options', 'হিসাবের অপশন'),
                     T('Turn {b:Min Meals}, {b:Shop Due}, {b:Initial Share}, {b:Rental Cost}, {b:Extra Cost}, {b:Best Manager} and {b:Month Trend} on or off, or leave someone out with {b:Who Shares}.',
                       '{b:Min Meals}, {b:Shop Due}, {b:Initial Share}, {b:Rental Cost}, {b:Extra Cost}, {b:Best Manager} আর {b:Month Trend} চালু বা বন্ধ করুন, অথবা {b:Who Shares} দিয়ে কাউকে বাদ দিন।')),
                    (T('Month Lock and Accountability', 'মাস লক আর জবাবদিহি'),
                     T('A month can change until the 7th of the next month, then it locks for everyone. Every change is listed in {b:Hostel Details → Accountability} with old and new figures, and nobody can delete it.',
                       'একটি মাস পরের মাসের ৭ তারিখ পর্যন্ত বদলানো যায়, তারপর সবার জন্য লক। প্রতিটি পরিবর্তন আগের ও নতুন সংখ্যাসহ {b:Hostel Details → Accountability}-তে থাকে, কেউ মুছতে পারে না।')),
                    (T('Announcements', 'ঘোষণা'),
                     T('{b:Send Announcement} reaches every member under the bell on Home. {r:Reset This Month} deletes the whole month and cannot be undone.',
                       '{b:Send Announcement} দিলে সবাই Home-এর ঘণ্টা চিহ্নে দেখবেন। {r:Reset This Month} পুরো মাস মুছে দেয়, ফেরানো যায় না।')),
                ],
            },
        ],
    },
]


# Worked examples, taken from the demo hostel in the screenshots, so the
# figures match what the reader sees. Update them with new screenshots.
EXAMPLES = {
    'meal': {
        'title': T('Rajib\'s Month, From the Picture', 'ছবি থেকে Rajib-এর মাস'),
        'rows': [
            (T('Meal rate', 'মিল রেট'), T('৳27570 ÷ 480 meals = ৳57.44', '৳27570 ÷ 480 মিল = ৳57.44')),
            (T('Meal cost', 'মিলের খরচ'), T('88 meals × ৳57.44 = ৳5054.50', '88 মিল × ৳57.44 = ৳5054.50')),
            (T('Spent', 'দিয়েছেন'), T('৳4480', '৳4480')),
            (T('Balance', 'হিসাব'), T('৳4480 − ৳5054.50 = {r:Pay ৳575}', '৳4480 − ৳5054.50 = {r:Pay ৳575}')),
        ],
    },
}


TROUBLE = [
    (T('Installing and Signing In', 'ইনস্টল আর সাইন ইন'), [
        (T('"App not installed as package conflicts with an existing package"', '"App not installed as package conflicts with an existing package"'),
         T('Your HostelMate was installed before 16 October. Uninstall it, install the new file and log in again. Nothing is lost.',
           'আপনার HostelMate ১৬ অক্টোবরের আগে ইনস্টল করা। আনইনস্টল করে নতুন ফাইল ইনস্টল করুন আর আবার লগইন করুন। কিছুই হারাবে না।')),
        (T('The download is blocked or stuck', 'ডাউনলোড আটকে আছে'),
         T('Open the browser\'s Downloads list and choose {b:Keep} or {b:Download anyway}. If Play Protect asks, choose {b:Install anyway}.',
           'ব্রাউজারের Downloads খুলে {b:Keep} বা {b:Download anyway} চাপুন। Play Protect জিজ্ঞেস করলে {b:Install anyway} চাপুন।')),
        (T('"Can\'t install from this source"', '"Can\'t install from this source"'),
         T('Tap {b:Settings}, turn on {b:Allow from this source}, go back and tap {b:Install}.',
           '{b:Settings} চাপুন, {b:Allow from this source} চালু করুন, ফিরে এসে {b:Install} চাপুন।')),
        (T('The app opens and closes at once', 'অ্যাপ খুলেই বন্ধ হয়ে যায়'),
         T('You may have the wrong file for your phone. Uninstall it and install the normal 64-bit {b:HostelMate.apk}.',
           'হয়তো ফোনের জন্য ভুল ফাইল। আনইনস্টল করে সাধারণ 64-bit {b:HostelMate.apk} ইনস্টল করুন।')),
        (T('The verification email never came', 'ভেরিফিকেশন ইমেইল আসেনি'),
         T('Check Spam and Promotions; it comes from noreply@…firebaseapp.com. Make sure the email you typed is right.',
           'Spam আর Promotions দেখুন; ইমেইলটি noreply@…firebaseapp.com থেকে আসে। ইমেইল ঠিকানা ঠিক লিখেছেন কি না দেখুন।')),
        (T('I forgot my password', 'পাসওয়ার্ড ভুলে গেছি'),
         T('Tap {b:Forgot Password?} on the Sign In page and open the link in your email.',
           'Sign In পেজে {b:Forgot Password?} চেপে ইমেইলে আসা লিংক খুলুন।')),
        (T('I have an iPhone or a laptop', 'আমার iPhone বা ল্যাপটপ'),
         T('Use the web version at hostelmate.web.app/app with the same account.',
           'একই অ্যাকাউন্ট দিয়ে hostelmate.web.app/app-এ ওয়েব ভার্সন চালান।')),
    ]),
    (T('Joining and the Hostel', 'যোগ দেওয়া আর হোস্টেল'), [
        (T('The hostel code doesn\'t work', 'হোস্টেল কোড কাজ করছে না'),
         T('Type it exactly as sent. The admin must keep {b:Allow New Members} on.',
           'যেভাবে পাঠানো হয়েছে ঠিক সেভাবে লিখুন। অ্যাডমিনকে {b:Allow New Members} চালু রাখতে হবে।')),
        (T('Nothing can be added; the hostel is read-only', 'কিছু যোগ করা যাচ্ছে না'),
         T('The activation has ended. An admin renews it in {b:Hostel Details → Activation}. All records are safe.',
           'অ্যাক্টিভেশন শেষ। অ্যাডমিন {b:Hostel Details → Activation} থেকে নবায়ন করবেন। সব হিসাব নিরাপদ থাকে।')),
        (T('A member has no smartphone', 'কোনো সদস্যের স্মার্টফোন নেই'),
         T('An admin adds them with {b:Add Member Without App} and records their meals and expenses.',
           'অ্যাডমিন {b:Add Member Without App} দিয়ে যোগ করে তার মিল আর খরচ লিখবেন।')),
        (T('I want to leave or move to another hostel', 'হোস্টেল ছাড়তে বা বদলাতে চাই'),
         T('Use {b:Leave Hostel} in Hostel Details. Your past records stay. The only admin must first make someone else admin.',
           'Hostel Details-এ {b:Leave Hostel} চাপুন। আগের হিসাব থেকে যায়। একমাত্র অ্যাডমিন হলে আগে অন্য কাউকে অ্যাডমিন বানান।')),
        (T('A member left in the middle of the month', 'মাসের মাঝে কেউ চলে গেছেন'),
         T('An admin chooses how their month counts: {b:Leave Out of This Month}, {b:Charge Eaten Meals Only} or {b:Charge at Least Min Meals}.',
           'অ্যাডমিন বেছে নেবেন তার মাস কীভাবে হিসাব হবে: {b:Leave Out of This Month}, {b:Charge Eaten Meals Only} বা {b:Charge at Least Min Meals}।')),
    ]),
    (T('Meals', 'মিল'), [
        (T('Today\'s meal is grey and not in the total', 'আজকের মিল ধূসর, মোটে নেই'),
         T('Normal: lunch counts from 11 AM, dinner from 3 PM.',
           'এটাই নিয়ম: দুপুর ১১টা আর রাত বিকেল ৩টা থেকে হিসাবে আসে।')),
        (T('Days show {b:Auto} or meals I didn\'t eat', '{b:Auto} বা না খাওয়া মিল দেখাচ্ছে'),
         T('They come from your {b:Meal Plan}. Save the real number for that day, or add an away period.',
           'এগুলো আপনার {b:Meal Plan} থেকে। ঐ দিনের আসল সংখ্যা সেভ করুন, অথবা বাইরে থাকার সময় যোগ করুন।')),
        (T('I can\'t change a past day', 'আগের দিন বদলাতে পারছি না'),
         T('Your admin turned off {b:Edit Their Entries}. Ask for {b:Allow Past Meal Edits for 1 Day}.',
           'অ্যাডমিন {b:Edit Their Entries} বন্ধ রেখেছেন। {b:Allow Past Meal Edits for 1 Day} দিতে বলুন।')),
        (T('Last month can\'t be changed at all', 'আগের মাস একদমই বদলানো যাচ্ছে না'),
         T('After the 7th it is locked for everyone, admins included.',
           '৭ তারিখের পর অ্যাডমিনসহ সবার জন্য লক হয়ে যায়।')),
        (T('I can\'t add meals at all', 'একদমই মিল দিতে পারছি না'),
         T('The admin turned off {b:Add Meals} for members, or the hostel is not active.',
           'অ্যাডমিন {b:Add Meals} বন্ধ রেখেছেন, অথবা হোস্টেল অ্যাক্টিভ নেই।')),
        (T('Everyone\'s lunch shows {r:Off}', 'সবার দুপুরে {r:Off}'),
         T('An admin turned the meal off for that day (Meal Off). It counts as no meal.',
           'অ্যাডমিন সেদিনের মিল বন্ধ করেছেন (Meal Off)। কোনো মিল ধরা হয় না।')),
    ]),
    (T('Expenses', 'খরচ'), [
        (T('An expense went to the wrong person', 'খরচ ভুল জনের নামে'),
         T('It counts for {b:Paid By}. Change your own, or ask an admin.',
           '{b:Paid By}-তে যার নাম তার নামে ধরা হয়। নিজেরটা বদলান, নইলে অ্যাডমিনকে বলুন।')),
        (T('I added an expense twice', 'একই খরচ দুবার দিয়েছি'),
         T('Ask an admin to {r:delete} one from the ⋮ menu. It stays in Accountability.',
           'অ্যাডমিনকে ⋮ মেনু থেকে একটি {r:delete} করতে বলুন। Accountability-তে রেকর্ড থাকবে।')),
        (T('Rent or a bill is in the expenses', 'ভাড়া বা বিল খরচে চলে গেছে'),
         T('Rent and bills belong in {b:Rental Cost}, one-off items in {b:Extra Cost}; otherwise they raise the meal rate.',
           'ভাড়া আর বিল {b:Rental Cost}-এ, একবারের জিনিস {b:Extra Cost}-এ রাখুন; নইলে মিল রেট বেড়ে যায়।')),
    ]),
    (T('Balance and Money', 'হিসাব আর টাকা'), [
        (T('My balance looks wrong', 'আমার হিসাব ভুল মনে হচ্ছে'),
         T('Tap your name on Balance to see meals, cost and spent. Then check your days on Meals and your entries on Expenses.',
           'Balance-এ নিজের নামে চেপে মিল, খরচ আর দেওয়া টাকা দেখুন। তারপর Meals আর Expenses-এ নিজের এন্ট্রি মিলিয়ে দেখুন।')),
        (T('I am charged for more meals than I ate', 'যত খেয়েছি তার চেয়ে বেশি মিল ধরা'),
         T('{b:Min Meals} is on: everyone pays at least that many. Ask your admin.',
           '{b:Min Meals} চালু আছে: সবাই কমপক্ষে ততগুলো মিলের টাকা দেন। অ্যাডমিনকে জিজ্ঞেস করুন।')),
        (T('The meal rate changes during the day', 'দিনের মধ্যে মিল রেট বদলায়'),
         T('Meals count at 11 AM and 3 PM, and new expenses change it at once.',
           '১১টা আর ৩টায় মিল যোগ হয়, আর নতুন খরচ দিলে সাথে সাথে বদলায়।')),
        (T('Someone shouldn\'t pay rent or a bill', 'কেউ ভাড়া বা বিল দেবেন না'),
         T('An admin leaves them out in {b:Balance Options → Who Shares}.',
           'অ্যাডমিন {b:Balance Options → Who Shares} থেকে তাকে বাদ দেবেন।')),
        (T('How do we share the month\'s result?', 'মাসের হিসাব কীভাবে সবাইকে দেব?'),
         T('On Balance, tap the share icon on {b:Total Calculation} and {b:Share as Picture}, or {b:Copy}.',
           'Balance-এ {b:Total Calculation}-এর শেয়ার চিহ্নে চেপে {b:Share as Picture} বা {b:Copy} করুন।')),
    ]),
]
