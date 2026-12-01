"""Admission Bachelor 1 Cybersécurité 2026, QCM v9 (01/12/2026).

Version « accessible » du QCM B1 : mêmes compétences que la v8 de Dylan, mais
- ordre fixe en cinq parties, de la plus rassurante à la plus technique, et du plus
  facile au plus difficile dans chaque partie (seules les réponses sont mélangées) ;
- aucune connaissance technique exigée : la règle est donnée dans l'énoncé ;
- chaque question se suffit à elle-même ;
- plus de code Python, un seul piège « on ne peut pas savoir ».

Usage : python3 supabase/seed/admission-2026/src/b1_v9.py
Écrit b1-v9.json (format des sources) et b1-v9.cybersup-exam.json (import plateforme).

RAW : (énoncé, [bonnes réponses], [mauvaises réponses], domaine, explication).
Q   : même format que b1.py : (énoncé, [4 réponses], "A" ou "A,B,D", domaine, explication) ;
      réponse courte : (énoncé, None, [réponses acceptées], domaine, explication).
"""
import json, pathlib

TITLE = "Admission Bachelor 1 Cybersécurité 2026 (QCM v9)"
DESC = ("Au programme : 55 questions à choix multiples. Les 50 premières, en cinq parties (réflexes numériques, "
        "anglais, logique, suivre des instructions, culture numérique), ne demandent aucune connaissance technique : "
        "tout ce qu'il faut savoir est expliqué dans la question. Les 5 dernières sont des questions bonus, plus "
        "difficiles, où vous tapez vous-même la réponse : pas d'inquiétude si vous ne savez pas y répondre. Durée : 55 minutes. Une question à la fois, "
        "sans retour en arrière : une réponse validée est définitive.")

REFLEXES = "Réflexes numériques"
ANGLAIS = "Anglais"
LOGIQUE = "Logique et raisonnement"
ALGO = "Suivre des instructions"
CULTURE = "Culture numérique"
BONUS = "Bonus : repérage des pépites"
B = "Question bonus (plus difficile, pas d'inquiétude si vous ne savez pas).\n\n"

FLECHE = "Dans ces instructions, « x ← 4 » veut dire : on range la valeur 4 dans la case nommée x.\n\n"

RAW = [
# ---------------------------------------------------------------- 1. Réflexes numériques (12)
("Vous trouvez une clé USB dans un couloir de l'école. Que faites-vous ?",
 ["La remettre à l'accueil ou au service informatique, sans la brancher"],
 ["La brancher sur votre ordinateur pour retrouver son propriétaire",
  "L'effacer sur votre ordinateur avant de la garder pour vous",
  "La brancher sur un ordinateur de l'école, mieux protégé que le vôtre"],
 REFLEXES, "Une clé USB inconnue peut contenir un programme malveillant qui se lance dès le branchement. On ne la branche nulle part : on la remet à l'accueil ou au service informatique."),

("Vous recevez un SMS : « Votre colis est bloqué, réglez 1,99 € de frais ici » avec un lien vers laposte-livraison.info. Que faites-vous ?",
 ["Ne pas cliquer et vérifier le suivi sur le site officiel"],
 ["Payer tout de suite : la somme est faible, le risque aussi",
  "Répondre au SMS pour demander de quel colis il s'agit",
  "Cliquer sur le lien pour voir si le site a l'air sérieux"],
 REFLEXES, "C'est une arnaque classique : le lien mène à un faux site qui récupère les coordonnées bancaires. On vérifie toujours le suivi en allant soi-même sur le site ou l'application officielle."),

("Lequel de ces mots de passe est le plus solide ?",
 ["cheval-lampe-orage-violon"],
 ["Marie2008", "Azerty123!", "P@ssw0rd"],
 REFLEXES, "Un mot de passe long, fait de plusieurs mots sans lien entre eux, est bien plus difficile à deviner qu'un mot court avec quelques chiffres ou symboles, même s'il paraît plus simple."),

("Une application « lampe torche » demande l'accès à vos contacts, à vos SMS et à votre position. Que faites-vous ?",
 ["Refuser : une lampe n'a pas besoin de ces informations pour fonctionner"],
 ["Accepter : toutes les applications demandent ces accès à l'installation",
  "Accepter : les applications des magasins officiels sont toujours sûres",
  "Accepter, puis supprimer vos contacts du téléphone par précaution"],
 REFLEXES, "Une application ne doit accéder qu'à ce dont elle a besoin. Une lampe torche qui veut lire les contacts et les SMS cherche à collecter des données personnelles."),

("Pourquoi faut-il installer rapidement les mises à jour de son téléphone ou de son ordinateur ?",
 ["Elles corrigent des failles de sécurité que des pirates peuvent utiliser"],
 ["Elles suppriment les publicités et les applications inutiles",
  "Elles libèrent de la place pour installer d'autres applications",
  "Elles sont obligatoires par la loi pour tous les appareils connectés à Internet"],
 REFLEXES, "Les mises à jour corrigent des failles découvertes après la sortie de l'appareil. Tant qu'elles ne sont pas installées, ces failles restent utilisables par un attaquant."),

("Laquelle de ces informations est une donnée personnelle ?",
 ["Votre adresse e-mail"],
 ["La température à Paris aujourd'hui", "Le prix d'un forfait mobile", "Le nombre d'habitants en France"],
 REFLEXES, "Une donnée personnelle est une information qui permet d'identifier une personne, directement ou non : nom, adresse e-mail, numéro de téléphone, photo…"),

("À quoi sert la double authentification (un code reçu par SMS ou dans une application, en plus du mot de passe) ?",
 ["À bloquer quelqu'un qui a votre mot de passe mais pas votre téléphone"],
 ["À se connecter plus vite, sans avoir à retaper son mot de passe à chaque fois",
  "À sauvegarder automatiquement vos données sur votre téléphone",
  "À remplacer l'antivirus en bloquant les programmes dangereux"],
 REFLEXES, "Avec la double authentification, le mot de passe seul ne suffit plus : il faut aussi le code, que seul le propriétaire du téléphone reçoit."),

("Vous utilisez le même mot de passe sur tous vos sites. L'un de ces sites se fait voler la liste de ses mots de passe. Quel est le risque ?",
 ["Les voleurs essaient ce mot de passe sur vos autres comptes"],
 ["Aucun : seul le compte de ce site est concerné par le vol",
  "Votre ordinateur est infecté à la prochaine connexion à Internet",
  "Ce site prévient les autres, qui changent votre mot de passe"],
 REFLEXES, "Les attaquants testent les mots de passe volés sur les autres services (messagerie, réseaux sociaux, banque). Un mot de passe différent par site limite les dégâts à un seul compte."),

("Un ami vous écrit sur Instagram : « J'ai perdu mon téléphone, tu vas recevoir un code par SMS, tu peux me l'envoyer ? » Que faites-vous ?",
 ["Ne rien envoyer et joindre cet ami autrement : son compte est sans doute piraté"],
 ["Envoyer le code : c'est un ami, il n'y a aucune raison de se méfier",
  "Envoyer le code, puis changer votre propre mot de passe juste après, par précaution",
  "Lui demander d'abord son nom de famille, puis envoyer le code"],
 REFLEXES, "Ce code sert à prendre le contrôle de VOTRE compte. Le message vient très probablement d'un pirate qui utilise le compte de votre ami. On ne transmet jamais un code reçu par SMS."),

("Dans un café, deux réseaux Wi-Fi apparaissent : « Cafe_Gratuit » et « Cafe-Gratuit-Free ». Quel est le bon réflexe ?",
 ["Demander le nom exact au personnel : l'un des deux peut être un faux réseau"],
 ["Choisir le plus rapide des deux : c'est forcément le vrai réseau du café, mieux équipé",
  "Se connecter à n'importe lequel : les Wi-Fi publics sont tous contrôlés",
  "Se connecter aux deux en même temps pour avoir un meilleur débit"],
 REFLEXES, "Un pirate peut créer un réseau au nom ressemblant pour voir passer ce que font les personnes connectées. On vérifie le nom exact auprès du personnel."),

("Votre écran affiche soudain : « Vos fichiers sont bloqués. Payez 300 € pour les récupérer. » De quoi s'agit-il ?",
 ["D'un rançongiciel : un programme qui bloque les fichiers contre de l'argent"],
 ["D'une mise à jour payante du système, à régler pour continuer à utiliser l'ordinateur",
  "D'un antivirus qui a mis vos fichiers à l'abri en attendant le paiement",
  "D'une publicité sans conséquence, qui disparaît au redémarrage"],
 REFLEXES, "Un rançongiciel (ransomware) chiffre les fichiers et exige une rançon. Payer ne garantit rien : la vraie protection, ce sont des sauvegardes régulières."),

("Cochez les indices qui doivent faire penser à une arnaque dans un mail (3 réponses attendues) :",
 ["Une adresse d'expéditeur qui ne correspond pas au site officiel",
  "Une demande de mot de passe ou de coordonnées bancaires",
  "Une urgence : « sous 24 h, sinon votre compte sera bloqué »"],
 ["La présence du logo de l'entreprise en haut du message"],
 REFLEXES, "Adresse d'expéditeur douteuse, demande d'informations confidentielles et pression par l'urgence sont les trois signaux classiques. Le logo ne prouve rien : il se copie en deux clics."),

# ---------------------------------------------------------------- 2. Anglais (5)
("Un message affiche : « Access denied. Please contact your administrator. » Que signifie-t-il ?",
 ["L'accès est refusé ; il faut contacter l'administrateur"],
 ["L'accès est accordé par l'administrateur",
  "Le compte de l'administrateur a été supprimé",
  "Il faut redémarrer l'ordinateur pour continuer"],
 ANGLAIS, "« Access denied » : accès refusé. « Please contact your administrator » : veuillez contacter votre administrateur."),

("Un site affiche : « Your password must contain at least 12 characters. » Que signifie ce message ?",
 ["Le mot de passe doit contenir au moins 12 caractères"],
 ["Le mot de passe doit contenir au maximum 12 caractères",
  "Le mot de passe doit contenir exactement 12 caractères",
  "Le mot de passe doit contenir 12 chiffres"],
 ANGLAIS, "« At least » signifie « au moins » : 12 caractères ou plus."),

("Un message affiche : « The update will be installed when you restart your device. » Que signifie-t-il ?",
 ["La mise à jour sera installée au redémarrage de l'appareil"],
 ["La mise à jour est déjà installée sur l'appareil",
  "L'appareil va redémarrer tout de suite",
  "La mise à jour a échoué, il faut recommencer"],
 ANGLAIS, "« Will be installed » : sera installée. « When you restart your device » : quand vous redémarrerez votre appareil."),

("Un SMS indique : « Do not share your verification code with anyone, including our staff. » Que faut-il comprendre ?",
 ["Ne donner le code à personne, pas même au personnel de l'entreprise"],
 ["Donner le code uniquement au personnel de l'entreprise",
  "Le personnel de l'entreprise va vous appeler pour vous demander ce code",
  "Le code peut être partagé avec les membres de sa famille"],
 ANGLAIS, "« Do not share… with anyone » : ne le partagez avec personne. « Including our staff » : y compris notre personnel."),

("Le navigateur affiche : « Warning: this file may harm your computer. Keep anyway? » Que signifie ce message ?",
 ["Le fichier pourrait abîmer votre ordinateur ; voulez-vous le garder quand même ?"],
 ["Le fichier a été supprimé de l'ordinateur ; voulez-vous le restaurer ?",
  "Le fichier est trop gros pour l'ordinateur ; voulez-vous le compresser ?",
  "Le fichier a été réparé par le navigateur ; voulez-vous l'ouvrir ?"],
 ANGLAIS, "« May harm your computer » : peut endommager votre ordinateur. « Keep anyway? » : le conserver malgré tout ?"),

# ---------------------------------------------------------------- 3. Logique et raisonnement (15)
("Quel nombre complète la suite : 5, 10, 20, 40, … ?",
 ["80"], ["50", "60", "45"],
 LOGIQUE, "Chaque nombre est le double du précédent : 40 × 2 = 80."),

("Sur 200 mails reçus, 15 % sont des spams. Combien de spams avez-vous reçus ?",
 ["30"], ["15", "20", "45"],
 LOGIQUE, "10 % de 200 = 20 et 5 % de 200 = 10, donc 15 % = 30."),

("Une sauvegarde de 120 Go est copiée à la vitesse de 2 Go par minute. Combien de temps dure la copie ?",
 ["1 heure"], ["30 minutes", "2 heures", "4 heures"],
 LOGIQUE, "120 ÷ 2 = 60 minutes, soit 1 heure."),

("Léa est arrivée avant Tom. Tom est arrivé avant Inès. Qui est arrivé en dernier ?",
 ["Inès"], ["Tom", "Léa", "On ne peut pas savoir"],
 LOGIQUE, "L'ordre d'arrivée est Léa, puis Tom, puis Inès. Inès est donc arrivée en dernier."),

("Il est 22 h 45. Une sauvegarde dure 2 h 30. À quelle heure se termine-t-elle ?",
 ["1 h 15"], ["0 h 15", "1 h 45", "0 h 75"],
 LOGIQUE, "22 h 45 + 2 h = 0 h 45, puis + 30 min = 1 h 15."),

("Un message est codé : chaque lettre est remplacée par son rang dans l'alphabet (A = 1, B = 2, C = 3…). Que signifie 3 1 2 ?",
 ["CAB"], ["CBA", "BAC", "ABC"],
 LOGIQUE, "3 = C, 1 = A, 2 = B : le mot est CAB."),

("Quel nombre complète la suite : 1, 1, 2, 3, 5, 8, … ?",
 ["13"], ["11", "12", "16"],
 LOGIQUE, "Chaque nombre est la somme des deux précédents : 5 + 8 = 13."),

("Un mot est caché dans ce journal : prenez la première lettre de chaque ligne.\n\nPare-feu activé\nAccès refusé\nSession ouverte\nSauvegarde terminée\n\nQuel est le mot caché ?",
 ["PASS"], ["PARS", "SAPS", "PAOS"],
 LOGIQUE, "Les premières lettres des quatre lignes donnent P, A, S, S."),

("Tous les élèves de la classe B ont un badge. Léo n'a pas de badge. Que peut-on en conclure ?",
 ["Léo n'est pas dans la classe B"],
 ["Léo est dans la classe B", "Léo a perdu son badge", "On ne peut rien conclure"],
 LOGIQUE, "Si Léo était dans la classe B, il aurait un badge. Il n'en a pas : il n'est donc pas dans la classe B."),

("Un technicien installe un poste en 15 minutes. Combien de postes trois techniciens installent-ils en 1 heure, au même rythme ?",
 ["12"], ["4", "9", "45"],
 LOGIQUE, "Un technicien installe 4 postes en 1 heure (60 ÷ 15). À trois, ils en installent 3 × 4 = 12."),

("Dans cette grille, chaque ligne et chaque colonne contient une seule fois les symboles #, @ et $.\n\n# @ $\n@ $ #\n$ ? @\n\nQuel symbole remplace le « ? » ?",
 ["#"], ["@", "$", "On ne peut pas savoir"],
 LOGIQUE, "La dernière ligne contient déjà $ et @ : il ne manque que #. On vérifie avec la colonne du milieu, qui contient déjà @ et $."),

("Un cadenas à code a 3 molettes. Chaque molette va de 0 à 9. Combien de codes différents existe-t-il ?",
 ["1 000"], ["30", "999", "100"],
 LOGIQUE, "10 choix pour chaque molette : 10 × 10 × 10 = 1 000 codes, de 000 à 999."),

("Ana, Bilal et Chloé ont chacun trouvé un indice différent : une photo, un mail ou un mot de passe. Ana n'a pas trouvé la photo. Chloé a trouvé le mot de passe. Qui a trouvé le mail ?",
 ["Ana"], ["Bilal", "Chloé", "On ne peut pas savoir"],
 LOGIQUE, "Chloé a le mot de passe. Il reste la photo et le mail : Ana n'a pas la photo, elle a donc le mail, et Bilal a la photo."),

("Avec le code de César à décalage de 3, chaque lettre est remplacée par celle située 3 rangs plus loin dans l'alphabet (A devient D, B devient E, C devient F…). Comment s'écrit le mot CHAT ?",
 ["FKDW"], ["FKDV", "DIBU", "ZEXQ"],
 LOGIQUE, "C devient F, H devient K, A devient D, T devient W : FKDW."),

("« Si l'alarme sonne, alors la porte est ouverte. » Vous constatez que la porte est ouverte. Que peut-on en conclure ?",
 ["On ne peut pas savoir si l'alarme sonne"],
 ["L'alarme sonne", "L'alarme ne sonne pas", "La porte va se refermer"],
 LOGIQUE, "La phrase dit ce qui se passe quand l'alarme sonne. Elle ne dit pas que la porte ne s'ouvre que dans ce cas : la porte peut être ouverte pour une autre raison."),

# ---------------------------------------------------------------- 4. Suivre des instructions (10)
("Un programme suit ces instructions :\n\nRépéter 3 fois :\n    Afficher « bip »\n\nQu'affiche-t-il ?",
 ["bip bip bip"], ["bip", "bip 3", "3"],
 ALGO, "L'instruction « Afficher bip » est exécutée trois fois de suite."),

("Dans un programme, à quoi sert une boucle ?",
 ["À répéter plusieurs fois les mêmes instructions"],
 ["À relier l'ordinateur au réseau Internet de la maison",
  "À garder un mot de passe en mémoire",
  "À afficher une image sur l'écran"],
 ALGO, "Une boucle répète un bloc d'instructions, un nombre de fois donné ou tant qu'une condition est vraie."),

("Un programme suit ces instructions :\n\nâge ← 17\nSi âge est supérieur ou égal à 18 alors\n    Afficher « majeur »\nSinon\n    Afficher « mineur »\n\nQu'affiche-t-il ?",
 ["mineur"], ["majeur", "majeur puis mineur", "Rien du tout"],
 ALGO, "17 n'est pas supérieur ou égal à 18 : la condition est fausse, le programme exécute donc la partie « Sinon »."),

(FLECHE + "prix ← 20\nSi prix est supérieur à 15 alors\n    prix ← prix − 5\nAfficher prix\n\nQu'affiche ce programme ?",
 ["15"], ["20", "5", "25"],
 ALGO, "20 est supérieur à 15 : la condition est vraie, on retire 5. Il reste 15."),

(FLECHE + "a ← 3\nb ← a + 2\nAfficher a + b\n\nQu'affiche ce programme ?",
 ["8"], ["5", "3", "32"],
 ALGO, "a vaut 3, b vaut 3 + 2 = 5. Le programme affiche a + b = 3 + 5 = 8."),

("Un site refuse les mots de passe de moins de 8 caractères. Il suit ces instructions :\n\nSi le mot de passe a 8 caractères ou plus alors\n    Afficher « accepté »\nSinon\n    Afficher « trop court »\n\nVous tapez le mot de passe soleil. Qu'affiche le site ?",
 ["trop court"], ["accepté", "accepté puis trop court", "Rien du tout"],
 ALGO, "« soleil » compte 6 caractères, moins de 8 : la condition est fausse, le site affiche « trop court »."),

("Dans un jeu, le score suit ces instructions :\n\nAu départ, score vaut 10.\nÀ chaque réponse fausse, on retire 2 au score.\n\nUn joueur donne 3 réponses fausses. Combien vaut son score ?",
 ["4"], ["6", "7", "8"],
 ALGO, "3 réponses fausses retirent 3 × 2 = 6 points : 10 − 6 = 4."),

(FLECHE + "x ← 4\ny ← x × 2\nx ← y + 1\nAfficher x\n\nQu'affiche ce programme ?",
 ["9"], ["8", "5", "4"],
 ALGO, "x vaut 4. y vaut 4 × 2 = 8. Puis x reçoit 8 + 1 = 9 : l'ancienne valeur de x est remplacée."),

("Une porte s'ouvre dans deux cas seulement :\n- la personne a un badge valide ET tape le bon code ;\n- OU la personne est administrateur.\n\nPaul a un badge valide, tape un mauvais code et n'est pas administrateur. Que se passe-t-il ?",
 ["La porte reste fermée"],
 ["La porte s'ouvre", "La porte s'ouvre une seule fois", "On ne peut pas savoir"],
 ALGO, "Premier cas : il faut le badge ET le bon code, or le code est faux. Second cas : Paul n'est pas administrateur. Aucun des deux cas n'est rempli."),

(FLECHE + "total ← 0\nPour i allant de 1 à 4 :\n    total ← total + i\nAfficher total\n\n« Pour i allant de 1 à 4 » veut dire : on exécute la ligne suivante quatre fois, avec i = 1, puis 2, puis 3, puis 4.\n\nQu'affiche ce programme ?",
 ["10"], ["4", "5", "9"],
 ALGO, "On ajoute successivement 1, 2, 3 et 4 : 0 + 1 + 2 + 3 + 4 = 10."),

# ---------------------------------------------------------------- 5. Culture numérique (8)
("Quel est le rôle principal d'une box Internet à la maison ?",
 ["Relier les appareils de la maison à Internet"],
 ["Protéger les ordinateurs de la maison contre tous les virus",
  "Garder une copie des photos de la famille",
  "Rendre les ordinateurs de la maison plus rapides"],
 CULTURE, "La box relie le réseau de la maison (Wi-Fi, câble) au réseau de l'opérateur, donc à Internet."),

("Lequel de ces noms est celui d'un navigateur web (le logiciel qui sert à afficher les sites) ?",
 ["Firefox"], ["Gmail", "Windows", "Wikipédia"],
 CULTURE, "Firefox est un navigateur, comme Chrome, Safari ou Edge. Gmail est une messagerie, Windows un système d'exploitation, Wikipédia un site."),

("Votre clé USB a 64 Go de place libre. Un film pèse 2 Go. Combien de films peut-elle contenir ?",
 ["32"], ["128", "62", "16"],
 CULTURE, "64 ÷ 2 = 32 films."),

("Vos photos sont « dans le cloud ». Où sont-elles réellement enregistrées ?",
 ["Sur des ordinateurs d'une entreprise, accessibles par Internet"],
 ["Dans les antennes des opérateurs de téléphonie mobile",
  "Uniquement dans la mémoire de votre propre téléphone",
  "Dans des satellites qui tournent autour de la Terre"],
 CULTURE, "Le « cloud », ce sont des serveurs (de gros ordinateurs) installés dans des centres de données et accessibles par Internet. Les données sont donc chez quelqu'un d'autre."),

("Une adresse IP joue pour un appareil le même rôle qu'une adresse postale pour une maison. À quoi sert-elle ?",
 ["À identifier l'appareil sur le réseau pour pouvoir lui envoyer des données"],
 ["À rendre illisibles les données qui circulent sur le réseau",
  "À mesurer la vitesse de la connexion entre l'appareil et la box",
  "À retenir les sites visités pour les retrouver plus vite ensuite"],
 CULTURE, "Comme une adresse postale, l'adresse IP indique à qui remettre les données sur le réseau."),

("Que signifie le cadenas affiché à côté de l'adresse d'un site web ?",
 ["Les échanges avec le site sont protégés, mais le site peut être une arnaque"],
 ["Le site est officiel et ne présente aucun danger pour vos données",
  "Le site a été contrôlé et validé par un organisme de l'État avant sa mise en ligne",
  "Le site ne contient ni publicité ni logiciel espion"],
 CULTURE, "Le cadenas indique seulement que la connexion est chiffrée : personne ne peut lire ce qui circule. Un site frauduleux peut tout à fait afficher un cadenas."),

("Cochez ce qui fait partie du matériel d'un ordinateur, c'est-à-dire ce que l'on peut toucher (3 réponses attendues) :",
 ["L'écran", "Le processeur", "La mémoire vive"],
 ["Le navigateur web"],
 CULTURE, "L'écran, le processeur et la mémoire vive sont des composants physiques. Le navigateur web est un logiciel : un programme, que l'on ne peut pas toucher."),

("Un ordinateur compte en binaire, avec seulement des 0 et des 1. Dans un nombre binaire à 4 chiffres, les positions valent, de gauche à droite : 8, 4, 2 et 1. On additionne les positions où il y a un 1.\n\nExemple : 0101 vaut 4 + 1 = 5.\n\nCombien vaut 1010 ?",
 ["10"], ["12", "8", "1 010"],
 CULTURE, "1010 : il y a un 1 aux positions 8 et 2. 8 + 2 = 10."),

# ---------------------------------------------------------------- 6. Bonus : repérage des pépites (5)
# Questions de connaissance pure, à réponse courte saisie au clavier (pas de choix proposés) :
# impossible de répondre au hasard ou par déduction, seul un candidat qui pratique déjà sait.
# Format : (énoncé, [réponses acceptées], None, domaine, explication). Casse et espaces en trop ignorés.
# Domaine à part, sans plancher : le jury y lit un score sur 5 pour repérer les profils déjà avancés.
(B + "Sur quel port un serveur SSH écoute-t-il par défaut ? Répondez par un nombre.",
 ["22"], None,
 BONUS, "SSH (prise en main à distance en ligne de commande, chiffrée) utilise le port TCP 22."),

(B + "Quelle adresse IP désigne toujours la machine sur laquelle on se trouve (« localhost ») ? Écrivez l'adresse.",
 ["127.0.0.1", "::1"], None,
 BONUS, "127.0.0.1 est l'adresse de bouclage en IPv4 (::1 en IPv6) : elle désigne toujours la machine elle-même."),

(B + "Sous Linux, quel est le nom de la commande qui modifie les droits d'un fichier, par exemple pour le rendre exécutable ? Écrivez seulement le nom de la commande.",
 ["chmod", "chmod +x", "sudo chmod"], None,
 BONUS, "chmod modifie les droits d'un fichier. Par exemple, chmod +x script.sh ajoute le droit d'exécution."),

(B + "Quel est le nom de l'outil en ligne de commande le plus connu pour scanner les ports ouverts d'une machine ? Écrivez seulement son nom.",
 ["nmap", "n-map", "network mapper", "zenmap"], None,
 BONUS, "nmap (Network Mapper) repère les machines actives, les ports ouverts et les services qui y répondent. Zenmap est son interface graphique."),

(B + "Sur la page de connexion d'un site, quelqu'un tape ceci dans le champ identifiant :\n\n' OR 1=1 --\n\nComment s'appelle cette attaque ? Répondez en deux mots.",
 ["injection sql", "sql injection", "injections sql", "une injection sql", "l'injection sql", "injection de sql", "injection sql.", "sqli", "sql injection.", "injection sqli"], None,
 BONUS, "L'apostrophe ferme la chaîne prévue par le développeur, OR 1=1 rend la condition toujours vraie et -- met la suite en commentaire : c'est une injection SQL. Réponses proches à vérifier à la main sur la copie."),
]


def build():
    out = []
    for i, (prompt, good, bad, domain, expl) in enumerate(RAW):
        if bad is None:                 # réponse courte saisie au clavier
            out.append((prompt, None, good, domain, expl))
            continue
        assert len(good) + len(bad) == 4, prompt
        slot = (i * 3 + 1) % 4          # place de la bonne réponse (ou de l'intrus), répartie sur A à D
        if len(good) == 1:
            opts = bad[:slot] + good + bad[slot:]
            ans = "ABCD"[slot]
        else:
            opts = good[:slot] + bad + good[slot:]
            ans = ",".join(l for k, l in enumerate("ABCD") if k != slot)
        out.append((prompt, opts, ans, domain, expl))
    return out


Q = build()

FLOORS = {LOGIQUE: 0.3, ALGO: 0.3}   # pas de plancher sur les connaissances : elles s'apprennent en B1


def main():
    here = pathlib.Path(__file__).resolve().parent.parent
    ids = "abcd"
    questions = []
    for prompt, opts, ans, domain, expl in Q:
        if opts is None:
            questions.append({"type": "short_answer", "prompt": prompt, "options": {"placeholder": "Votre réponse"},
                              "correct": {"answers": ans, "case_sensitive": False},
                              "points": 1, "domain": domain, "explanation": expl})
            continue
        correct = [ids["ABCD".index(a)] for a in ans.split(",")]
        questions.append({"type": "mcq_multi" if len(correct) > 1 else "mcq_single", "prompt": prompt,
                          "options": [{"id": k, "text": t} for k, t in zip(ids, opts)],
                          "correct": correct, "points": 1, "domain": domain, "explanation": expl})
    exam = {"format": "cybersup-exam", "version": 1,
            "test": {"title": TITLE, "description": DESC, "formation": "Bachelor 1 Cybersécurité",
                     "duration_minutes": 55, "pass_mark": 25, "domain_floors": FLOORS,
                     "invite_only": True, "shuffle_questions": False, "shuffle_options": True},
            "questions": questions}
    (here / "b1-v9.cybersup-exam.json").write_text(json.dumps(exam, ensure_ascii=False, indent=1) + "\n")
    seed = {"title": TITLE, "description": DESC,
            "questions": [{"position": n, **q} for n, q in enumerate(questions, 1)]}
    (here / "b1-v9.json").write_text(json.dumps(seed, ensure_ascii=False, indent=1) + "\n")
    print(len(questions), "questions écrites")


if __name__ == "__main__":
    main()
