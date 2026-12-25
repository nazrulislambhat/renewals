#!/usr/bin/env python3
"""Writes the plain pages of the website: privacy, terms, delete-account, support.
Run `python3 site-src/pages.py` after changing the words here, or style.css.
The homepage comes from home.py; this stamps its files, so browsers fetch them again when they change."""
import hashlib, pathlib, re

SITE = pathlib.Path(__file__).parent.parent / 'site'
DATE = '25 December 2026'
MAIL = 'nazrul@tickpocket.com'
MARK = re.search(r'<symbol id="mark".*?</symbol>', (SITE / 'index.html').read_text(), re.S)[0]
def stamped(name):
    return f'/{name}?v={hashlib.sha256((SITE / name).read_bytes()).hexdigest()[:10]}'


LINKS = [('/privacy', 'Privacy'), ('/terms', 'Terms'), ('/delete-account', 'Delete account'), ('/support', 'Support')]


def mail(subject=''):
    q = '?subject=' + subject.replace(' ', '%20') if subject else ''
    return f'<a href="mailto:{MAIL}{q}">{MAIL}</a>'


PRIVACY = f'''
<div class="brief">
<p>TickPocket has no ads and no tracking, and your information is never sold.</p>
<p>On Android you can use it without an account, and then your items stay on your phone. With an account, your items are stored online so they can sync, and you can delete everything at any time.</p>
</div>

<h2 id="who">Who we are</h2>
<p>TickPocket is a StackNothing product, made in India. In this policy, “we” means StackNothing (Nazrul Islam), which decides how your information is used. “TickPocket” means the Android app, the web app at app.tickpocket.com and this website. For anything about privacy, write to {mail('TickPocket privacy')}.</p>

<h2 id="collect">What we keep</h2>
<h3>Without an account</h3>
<p>Your items, settings and any pictures you add are saved on your phone. We don’t receive them. If your phone makes its own backups, for example to your Google account, those may include TickPocket’s data. That backup belongs to you and we can’t see it.</p>
<h3>With an account</h3>
<ul>
<li><b>Your account:</b> your email address, and your password in a scrambled form that we can’t read back.</li>
<li><b>If you sign in with Google:</b> your name, email address, profile picture and Google account ID, as sent by Google. We never see your Google password.</li>
<li><b>Your items:</b> the name, price, dates, how often it repeats, reminder times, colour, icon or picture, any note you write, and what you answered: keep, cancel, paid or later.</li>
<li><b>Your settings:</b> the currency you chose.</li>
<li><b>Sign-in records:</b> the times you signed in, your IP address, and the type of browser or device. These help keep accounts safe.</li>
</ul>
<h3>When you write to us</h3>
<p>We keep your email address and what you wrote, so we can answer you. Your message passes through the email companies we use.</p>
<h3>What we don’t collect</h3>
<p>TickPocket never asks for your bank details, card numbers, contacts, location or messages. It doesn’t connect to your bank or read your email. Please don’t put passwords or card numbers in notes.</p>

<h2 id="use">How we use it</h2>
<ul>
<li>To show your items, keep them the same on all your devices and remind you on time.</li>
<li>To sign you in, confirm your email address and reset your password.</li>
<li>To keep the service safe, fix problems and answer you.</li>
<li>To meet a legal duty, if one applies.</li>
</ul>
<p>We don’t use your information for advertising, for profiling, or to train AI models.</p>
<p>Where the law asks for a legal reason, ours are: giving you the service you asked for, your consent (for example, when you choose Google sign-in), our legitimate interest in keeping TickPocket safe and working, and legal duties. You can take back your consent at any time by deleting your account.</p>

<h2 id="google">Information from Google</h2>
<p>If you choose “Continue with Google”, TickPocket asks only for your basic profile: your name, email address and profile picture. We use it to create your account and sign you in, and for nothing else. We don’t ask for access to your Gmail, Calendar, Drive or contacts.</p>
<p>TickPocket’s use of information received from Google follows the <a href="https://developers.google.com/terms/api-services-user-data-policy">Google API Services User Data Policy</a>, including the Limited Use requirements. You can remove TickPocket’s access in your <a href="https://myaccount.google.com/connections">Google account</a>.</p>

<h2 id="share">Who else is involved</h2>
<p>We don’t sell or rent your information. These companies help run TickPocket, and each receives only what its part needs:</p>
<dl>
<dt>Supabase</dt><dd>Stores accounts and synced items, and sends sign-in emails. Our database is in Mumbai, India.</dd>
<dt>Vercel</dt><dd>Delivers this website and the web app. Like any web host, it sees your IP address and which page you asked for.</dd>
<dt>Google</dt><dd>Signs you in, if you choose Google. It also provides some logos and, in the web app, may supply a font when you type letters ours doesn’t include.</dd>
<dt>GitHub</dt><dd>Holds the Android test version. The app contacts it to check for updates, so it sees your IP address.</dd>
</dl>
<p><b>Logos.</b> When you ask for a logo that isn’t built in, the Android app contacts that service’s own website and, if needed, Google’s icon service. The web app asks Google’s icon service through our web host. Only the website’s name is sent, never your prices, dates or notes.</p>
<p>We may also share information if the law requires it, or to protect someone’s safety. If TickPocket ever moves to a new owner, this policy will keep applying to what you’ve already given us, and we’ll tell you before anything changes.</p>
<p>Some of these companies work outside your country, so your information may be handled there under their own data protection commitments.</p>

<h2 id="cookies">Cookies and browser storage</h2>
<p>This website sets no cookies and has no analytics. The web app saves your sign-in and a copy of your items in your browser, so it can keep you signed in and open quickly. It uses that for nothing else.</p>

<h2 id="keep">How long we keep it</h2>
<ul>
<li>Your account and items stay until you delete them. When you delete an item, it is removed from our database.</li>
<li>When you delete your account, your profile and all your items and settings are erased from our database straight away.</li>
<li>Security logs, which can include your email address, IP address and sign-in times, may remain after that. So may copies in our providers’ backups, until those expire. We use them only for security and recovery. You can ask us to erase the logs we control.</li>
<li>We keep emails you send us for as long as we need them to help you.</li>
</ul>

<h2 id="safe">How we protect it</h2>
<p>Information travels over an encrypted connection. The database lets each account read and change only its own items. We can reach the database to run it, but we don’t look at your items unless you ask for help or we need to fix a problem.</p>
<p>No service can promise perfect security. If something goes wrong that affects your information, we’ll tell you and the authorities as the law requires.</p>

<h2 id="rights">Your choices and rights</h2>
<ul>
<li><b>See and correct:</b> open or edit any item in the app.</li>
<li><b>Delete:</b> remove your account in Settings, or follow the steps on <a href="/delete-account">Delete account</a>.</li>
<li><b>Get a copy, object or ask a question:</b> write to {mail('TickPocket privacy')}. We’ll reply within 30 days. We may first check that the account is yours.</li>
<li><b>Notifications:</b> turn them off in the app or in your phone’s settings.</li>
</ul>
<p>Depending on where you live, laws such as India’s Digital Personal Data Protection Act or the GDPR may give you more rights. These can include limiting how your information is used, naming someone to act for you, and complaining to your data protection authority. You can use those rights by writing to us.</p>

<h2 id="children">Children</h2>
<p>TickPocket isn’t made for children under 13. If the law where you live needs a parent’s permission at your age (in India, that means under 18), please use it only with that permission. If you think a child has given us information without it, tell us and we’ll delete it.</p>

<h2 id="changes">Changes to this policy</h2>
<p>If we change this policy, we’ll update the date at the top. If a change matters to you, we’ll also tell you in the app or by email before it takes effect.</p>
'''

TERMS = f'''
<div class="brief">
<p>TickPocket reminds you about payments and dates. It doesn’t make, stop or cancel any payment for you.</p>
<p>Reminders can fail, so please don’t rely on TickPocket alone for something important.</p>
</div>

<h2 id="agree">Agreeing to these terms</h2>
<p>These terms are between you and StackNothing (Nazrul Islam), which makes TickPocket (“we”). They cover the Android app, the web app and this website. By using TickPocket, you agree to them. If you don’t agree, please don’t use it. Our <a href="/privacy">privacy policy</a> explains how we handle your information.</p>

<h2 id="age">Who can use it</h2>
<p>You must be at least 13. If you’re under 18, or under the age of adulthood where you live, use TickPocket only with a parent’s or guardian’s permission.</p>

<h2 id="account">Your account</h2>
<p>On Android you can use TickPocket without an account. The web app needs one. Please give an email address you can open, keep your password to yourself, and tell us if you think someone else has used your account. You’re responsible for what happens in it unless we caused the problem.</p>

<h2 id="reminders">About reminders</h2>
<p>Reminders depend on things we don’t control: your phone being on, notifications being allowed, battery settings, the correct time and date, and your phone’s own software. Some phones delay or block notifications. Reminders currently come from the Android app, not the web app.</p>
<p>TickPocket shows the prices and dates you enter. It doesn’t check them with the company that charges you. Always confirm important dates and amounts with that company.</p>
<p>TickPocket isn’t financial, tax or legal advice.</p>

<h2 id="fair">Using it fairly</h2>
<p>Please don’t:</p>
<ul>
<li>break the law or harm other people with TickPocket</li>
<li>try to get into someone else’s account or items</li>
<li>attack, overload or get around the security of the service</li>
<li>upload pictures you have no right to use</li>
</ul>

<h2 id="yours">What’s yours and what’s ours</h2>
<p>Everything you add stays yours. You let us store, copy and show it only so TickPocket can work for you, for example by syncing it between your devices.</p>
<p>The TickPocket name, logo and design are ours. Other companies’ names and logos belong to those companies. We show them so you can recognise your own items. It doesn’t mean those companies support or are connected with TickPocket.</p>

<h2 id="price">Price</h2>
<p>TickPocket is free today. If we later offer a paid version, you’ll see the price before you pay, and we’ll never charge you without your clear agreement. Payments made through Google Play or the App Store will also follow that store’s payment and refund rules.</p>

<h2 id="test">Test versions and changes</h2>
<p>TickPocket is still being built. The Android version on this website is a test version, so it may have faults. We may add, change or remove features. If we ever close the service, we’ll give you reasonable notice where we can, so you have time to copy what you need.</p>

<h2 id="end">Stopping</h2>
<p>You can stop at any time and <a href="/delete-account">delete your account</a>. We may pause or close an account that seriously or repeatedly breaks these terms, or if the law requires it. We’ll tell you why unless the law or someone’s safety prevents it.</p>

<h2 id="liability">Our responsibility</h2>
<p>We work to keep TickPocket reliable, but we provide it “as is” and “as available”. As far as the law allows, we make no promise that it will always work, be free of faults or remind you on time.</p>
<p>As far as the law allows, we aren’t responsible for late fees, renewals you didn’t want, missed payments, lost data or other indirect losses from using TickPocket or being unable to use it. If we are found responsible for something, our total responsibility is limited to what you paid us for TickPocket in the 12 months before it happened.</p>
<p>Nothing here removes rights that the law says can’t be removed, including your rights as a consumer, or our responsibility for fraud or for harm that the law doesn’t let us limit.</p>

<h2 id="law">Law and disagreements</h2>
<p>If something goes wrong, please write to us first and we’ll try to put it right. These terms follow the laws of India, and courts in India will settle disputes. If you’re a consumer elsewhere, you keep the protection of your local law and may be able to use your local courts.</p>

<h2 id="changes">Changes to these terms</h2>
<p>If we change these terms, we’ll update the date at the top. If a change matters to you, we’ll tell you in the app or by email before it takes effect. If one part of these terms can’t be used, the rest still applies.</p>

<h2 id="contact">Contact</h2>
<p>Write to {mail('TickPocket terms')}.</p>
'''

DELETE = f'''
<div class="brief">
<p>You can delete your TickPocket account yourself, in the Android app or in any web browser. You don’t need to install the app again.</p>
</div>

<h2 id="browser">In a web browser</h2>
<ol>
<li>Open <a href="https://app.tickpocket.com">app.tickpocket.com</a> and sign in.</li>
<li>Open Settings.</li>
<li>Choose Delete account, then Delete to confirm.</li>
</ol>

<h2 id="android">In the Android app</h2>
<ol>
<li>Open TickPocket and go to Settings.</li>
<li>Choose Delete account, then Delete to confirm.</li>
</ol>

<h2 id="email">By email</h2>
<p>If you can’t sign in, write to {mail('Delete my TickPocket account')} from the email address on your account, with the subject “Delete my TickPocket account”. We’ll delete it within 30 days and tell you when it’s done. We may first check that the account is yours.</p>

<h2 id="erased">What is erased</h2>
<p>Your account, including your email address and any profile details from Google, and all your items, notes, pictures and settings are erased from our database straight away. This can’t be undone.</p>

<h2 id="remains">What may remain</h2>
<ul>
<li>Security logs, which can include your email address, IP address and sign-in times. You can ask us to erase the ones we control.</li>
<li>Copies in our providers’ backups, until those expire.</li>
<li>Emails you’ve sent us.</li>
</ul>
<p>On other devices where you were signed in, sign out or uninstall TickPocket to remove the copy saved there.</p>

<h2 id="some">Delete only some of it</h2>
<p>You don’t have to delete your account to remove an item. On a phone, open See all, choose the item, then Change the price or date, then More options, and tap the bin. On a computer, open the item and choose Delete.</p>

<h2 id="none">If you never made an account</h2>
<p>Your items are only on your phone. Uninstall TickPocket, or clear its storage in your phone’s settings, to remove them. If your phone makes its own backups, you can delete those in your phone’s backup settings.</p>
'''

SUPPORT = f'''
<div class="brief">
<p>Write to {mail('TickPocket help')} and tell us what happened, which phone or browser you use, and the TickPocket version if you know it.</p>
</div>

<h2 id="late">A reminder didn’t arrive</h2>
<ol>
<li>In TickPocket, open Settings and check that Notifications is on.</li>
<li>If you see “Reminders may arrive late”, tap it and allow exact times.</li>
<li>In your phone’s battery settings, let TickPocket run without limits. Some phones stop apps in the background.</li>
</ol>

<h2 id="web">Reminders and the web app</h2>
<p>Reminders come from the Android app for now. Sign in there with the same account and your items will appear.</p>

<h2 id="sync">Something didn’t sync</h2>
<p>Check that both devices use the same account. Then open Settings and choose Sync now, next to your email address. Changes you made offline stay safe on your device until then.</p>

<h2 id="password">You forgot your password</h2>
<p>On the sign-in page, choose the forgotten password option and enter your email address. If the email doesn’t arrive, look in your spam folder.</p>

<h2 id="privacy">Your information</h2>
<p>Read the <a href="/privacy">privacy policy</a>, or see how to <a href="/delete-account">delete your account</a>.</p>
'''


def page(slug, title, about, body, dated=True):
    heads = re.findall(r'<h2 id="([^"]+)">(.*?)</h2>', body)
    toc = ''
    if dated:
        toc = '<nav class="toc" aria-label="On this page"><ul>' + ''.join(f'<li><a href="#{i}">{t}</a></li>' for i, t in heads) + '</ul></nav>'
    when = f'<p>Last updated {DATE}</p>' if dated else ''
    here = lambda u: ' aria-current="page"' if u == '/' + slug else ''
    foot = '\n    '.join(f'<a href="{u}"{here(u)}>{t}</a>' for u, t in LINKS)
    (SITE / f'{slug}.html').write_text(f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} - TickPocket</title>
<meta name="description" content="{about}">
<meta name="theme-color" content="#C5161D">
<meta name="color-scheme" content="light">
<link rel="canonical" href="https://tickpocket.com/{slug}">
<meta property="og:url" content="https://tickpocket.com/{slug}">
<meta property="og:type" content="website">
<meta property="og:title" content="{title} - TickPocket">
<meta property="og:description" content="{about}">
<meta property="og:image" content="https://tickpocket.com/img/link-preview-2.jpg">
<link rel="icon" href="/favicon.ico" sizes="32x32">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="preload" href="/fonts/instrument-sans-600.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="{stamped('style.css')}">
</head>
<body>
<svg width="0" height="0" style="position:absolute" aria-hidden="true">{MARK}</svg>
<a class="skip" href="#main">Skip to the page</a>
<header class="top">
  <a class="brand" href="/" aria-label="TickPocket home"><svg aria-hidden="true"><use href="#mark"/></svg>TickPocket</a>
</header>
<main id="main">
<div class="title"><h1>{title}</h1>{when}</div>
<div class="paper">
{toc}
<article class="text">{body}</article>
</div>
</main>
<footer class="foot">
  <p>A <a href="https://stacknothing.com">StackNothing</a> product</p>
  <nav aria-label="Help and policies">
    {foot}
  </nav>
</footer>
</body>
</html>
''')


page('privacy', 'Privacy policy', 'What TickPocket keeps, why, who helps run it, and how to delete it.', PRIVACY)
page('terms', 'Terms of use', 'The terms for using TickPocket on Android and the web.', TERMS)
page('delete-account', 'Delete your account', 'How to delete your TickPocket account and everything in it.', DELETE, dated=False)
page('support', 'Support', 'Help with TickPocket reminders, syncing and accounts.', SUPPORT, dated=False)

home = SITE / 'index.html'
home.write_text(re.sub(r'/(style\.css|app\.js)(\?v=\w+)?(?=")', lambda m: stamped(m[1]), home.read_text()))
