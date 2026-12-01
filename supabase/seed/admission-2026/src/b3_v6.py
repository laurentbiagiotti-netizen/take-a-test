"""Admission Bachelor 3 Cybersécurité 2026, QCM v6 « Une semaine chez Atelier Nova » (01/12/2026).

Épreuve en fil rouge : le candidat vit sa première semaine d'alternance dans une PME fictive
(Atelier Nova, 80 salariés). Chaque question part d'une situation de terrain : sortie de commande,
extrait de journal, mail, règle de pare-feu, ticket. Niveau visé : sortie de BTS SIO SISR ou CIEL IR,
comme la v5. Ordre fixe (du lundi au vendredi), seules les réponses sont mélangées.

Usage : python3 supabase/seed/admission-2026/src/b3_v6.py
"""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from _qcm import build, write

TITLE = "Admission Bachelor 3 Cybersécurité 2026 : une semaine chez Atelier Nova"
DESC = ("Vous commencez votre alternance au service informatique d'Atelier Nova, une entreprise de 80 salariés. "
        "Du lundi au vendredi, vous traitez 50 situations réelles : pannes réseau, comptes et droits, "
        "tentative d'hameçonnage, scripts, pare-feu. Chaque question se suffit à elle-même. Durée : 50 minutes. "
        "Une question à la fois, sans retour en arrière : une réponse validée est définitive.")

RES = "Réseaux"
SYS = "Systèmes"
CYB = "Cybersécurité"
SCR = "Scripting et programmation"
DIA = "Logique et diagnostic"

PLAN = ("Réseau d'Atelier Nova : bureaux en 192.168.10.0/24, serveurs en 192.168.20.0/24, "
        "Wi-Fi invités en 192.168.30.0/24. La passerelle de chaque réseau finit par .254.\n\n")

RAW = [
# ================================================================ LUNDI : prise de poste, le réseau
("LUNDI, 9 h. On vous confie un poste qui « n'a pas de réseau ». La commande ipconfig affiche :\n\nAdresse IPv4 : 169.254.18.7\nMasque : 255.255.0.0\nPasserelle par défaut : (vide)\n\nQuelle est la cause la plus probable ?",
 ["Le poste n'a reçu aucune réponse d'un serveur DHCP"],
 ["Le serveur DNS de l'entreprise est tombé en panne",
  "Le poste a reçu une adresse publique par erreur",
  "Le pare-feu de l'entreprise bloque ce poste depuis sa mise en service"],
 RES, "Une adresse en 169.254.x.x (APIPA) est attribuée par le poste lui-même quand aucun serveur DHCP ne répond : câble, VLAN, service DHCP arrêté ou plage épuisée."),

(PLAN + "Votre poste a maintenant l'adresse 192.168.10.57/24. Vous ouvrez un dossier sur le serveur de fichiers 192.168.20.5. Par où passent vos paquets ?",
 ["Par la passerelle 192.168.10.254, car le serveur est dans un autre réseau"],
 ["Directement vers le serveur, car les deux adresses commencent par 192.168",
  "Par le serveur DNS, qui transmet ensuite les paquets au serveur de fichiers",
  "Par le serveur DHCP, qui connaît les adresses de tous les postes"],
 RES, "Avec un masque /24, 192.168.10.57 et 192.168.20.5 sont dans deux réseaux différents. Le poste envoie donc ses paquets à sa passerelle, qui les route."),

("Depuis votre poste :\n\nping 192.168.20.5 : réponse en 1 ms\nping srv-fichiers : « Impossible de trouver l'hôte srv-fichiers »\n\nOù se situe le problème ?",
 ["Dans la résolution de noms (DNS)"],
 ["Dans le câble réseau du poste", "Dans le routage entre les deux réseaux", "Dans le service DHCP"],
 DIA, "Le serveur répond par son adresse IP : le réseau et le routage fonctionnent. Seule la traduction du nom en adresse échoue : c'est le DNS (serveur DNS configuré, enregistrement manquant)."),

("Le responsable veut un réseau dédié aux 25 caméras de l'entrepôt, le plus petit possible. Quel masque proposez-vous ?",
 ["/27, soit 30 adresses utilisables"],
 ["/28, soit 14 adresses utilisables", "/26, soit 62 adresses utilisables", "/24, soit 254 adresses utilisables"],
 RES, "Un /27 offre 32 adresses, dont 30 utilisables : c'est le plus petit réseau qui accueille 25 caméras. Un /28 (14 adresses) est trop petit."),

("La borne Wi-Fi de l'accueil diffuse deux réseaux : « Nova-Bureaux » (VLAN 10) et « Nova-Invités » (VLAN 30). Comment configurer le port du switch où elle est branchée ?",
 ["En mode trunk (802.1Q), pour transporter les deux VLAN"],
 ["En mode accès dans le VLAN 10, le VLAN 30 passera aussi",
  "En mode accès dans le VLAN 30, le plus sensible des deux",
  "En désactivant les VLAN sur ce port, pour tout laisser passer"],
 RES, "Un port en mode accès ne transporte qu'un seul VLAN. Pour faire passer plusieurs VLAN sur un même lien, on utilise un port trunk, où les trames sont étiquetées (802.1Q)."),

(PLAN + "Les visiteurs connectés au Wi-Fi invités doivent accéder à Internet, mais jamais aux serveurs. Quelle règle de pare-feu répond au besoin ?",
 ["Bloquer 192.168.30.0/24 vers 192.168.20.0/24 et autoriser 192.168.30.0/24 vers Internet"],
 ["Autoriser 192.168.30.0/24 vers 192.168.20.0/24 et bloquer 192.168.30.0/24 vers Internet",
  "Bloquer 192.168.20.0/24 vers Internet et autoriser 192.168.30.0/24 vers tous les réseaux",
  "Autoriser 192.168.30.0/24 vers tous les réseaux et masquer le nom du Wi-Fi invités"],
 RES, "On interdit explicitement les flux du réseau invités vers le réseau des serveurs et on n'autorise que la sortie vers Internet. Masquer le nom du Wi-Fi ne filtre rien."),

("Les postes des bureaux consultent l'intranet à l'adresse https://intranet.atelier-nova.example. Quel port faut-il autoriser vers le serveur web ?",
 ["TCP 443"], ["TCP 80", "UDP 53", "TCP 3389"],
 RES, "HTTPS utilise par défaut le port TCP 443. Le port 80 sert à HTTP (non chiffré), 53 au DNS, 3389 au bureau à distance."),

("Un commercial en télétravail doit accéder au serveur de fichiers. Quelle solution proposez-vous ?",
 ["Un VPN avec authentification forte, sans exposer le serveur sur Internet"],
 ["Ouvrir le port 445 du serveur de fichiers sur Internet, avec un mot de passe",
  "Ouvrir le bureau à distance (port 3389) du serveur sur Internet",
  "Lui envoyer chaque semaine les fichiers sur une messagerie personnelle"],
 RES, "Les partages de fichiers (445) et le bureau à distance (3389) exposés sur Internet sont des portes d'entrée classiques des rançongiciels. Le VPN crée un tunnel chiffré et authentifié vers le réseau interne."),

("Sur un poste des bureaux, la commande arp -a affiche :\n\n192.168.10.254    00-1a-2b-3c-4d-5e\n192.168.10.87     00-1a-2b-3c-4d-5e\n\nLa passerelle (.254) et le poste .87 ont la même adresse MAC. Que faut-il soupçonner ?",
 ["Le poste .87 se fait peut-être passer pour la passerelle (usurpation ARP)"],
 ["Le serveur DHCP a distribué deux fois la même adresse IP à ces deux équipements du réseau",
  "Le poste .87 a simplement le même fabricant de carte réseau",
  "La table ARP est vide : il faut redémarrer le poste"],
 CYB, "Deux adresses IP qui pointent vers la même adresse MAC, dont celle de la passerelle, est le signe typique d'un empoisonnement ARP : un poste intercepte le trafic destiné à la passerelle."),

("Depuis un poste des bureaux, la commande tracert 192.168.20.5 donne :\n\n1    1 ms    192.168.10.254\n2    *    *    *    Délai d'attente dépassé\n3    *    *    *    Délai d'attente dépassé\n\nOù cherchez-vous en priorité ?",
 ["Après la passerelle : routage ou filtrage entre les deux réseaux, ou serveur éteint"],
 ["Sur le poste : sa carte réseau ou son câble sont en panne",
  "Sur le serveur DHCP : le poste n'a pas reçu d'adresse et ne peut joindre aucune machine du réseau",
  "Sur le serveur DNS : le nom du serveur n'est pas résolu"],
 DIA, "Le premier saut répond : le poste et sa passerelle fonctionnent. Le blocage se situe au-delà : règle de pare-feu, route manquante ou serveur injoignable. Le DNS n'intervient pas, on a utilisé une adresse IP."),

# ================================================================ MARDI : comptes, droits, serveurs
("MARDI. Six commerciaux viennent d'arriver et doivent accéder au dossier partagé « Commercial ». Quelle est la bonne pratique dans Active Directory ?",
 ["Les placer dans un groupe « Commercial » et donner les droits à ce groupe"],
 ["Ajouter les six comptes un par un dans les droits du dossier",
  "Leur donner à tous le mot de passe d'un compte commun",
  "Donner les droits au groupe « Tout le monde », plus simple à gérer au quotidien pour le service"],
 SYS, "On attribue les droits à des groupes, jamais compte par compte : l'arrivée ou le départ d'une personne se gère alors en l'ajoutant ou en la retirant du groupe."),

("Le dossier « Paie » est partagé avec le droit de partage « Modification » pour le groupe RH. Léa, membre de ce groupe, n'a que le droit NTFS « Lecture ». Que peut-elle faire en passant par le réseau ?",
 ["Lire les fichiers, sans pouvoir les modifier"],
 ["Lire et modifier les fichiers", "Rien du tout : les deux droits se contredisent et s'annulent", "Tout faire, y compris changer les droits"],
 SYS, "Quand on accède par le réseau, c'est le droit le plus restrictif entre le partage et NTFS qui s'applique : ici, la lecture."),

("Sur le serveur Linux, ls -l affiche :\n\n-rwxr-x--- 1 root compta 2048 cloture.sh\n\nTom est membre du groupe compta. Que peut-il faire de ce fichier ?",
 ["Le lire et l'exécuter, mais pas le modifier"],
 ["Le lire, le modifier et l'exécuter", "Seulement le lire", "Rien : seul root, le propriétaire, a accès à ce fichier"],
 SYS, "Les droits se lisent par blocs de trois : rwx pour le propriétaire (root), r-x pour le groupe (compta), --- pour les autres. Tom, dans le groupe, peut lire et exécuter."),

("Un salarié quitte Atelier Nova ce soir. Que faites-vous de son compte Active Directory ?",
 ["Le désactiver et le retirer de ses groupes, puis le supprimer plus tard"],
 ["Le supprimer tout de suite pour libérer la licence",
  "Le laisser actif pour que son remplaçant l'utilise",
  "Changer seulement son nom pour celui du remplaçant, qui reprendra ses accès"],
 SYS, "On désactive d'abord : l'accès est coupé, mais les données, la boîte mail et l'historique restent disponibles. La suppression intervient après la durée de conservation prévue."),

("La direction veut que les postes du service Comptabilité se verrouillent après 10 minutes d'inactivité, et seulement ceux-là. Comment faites-vous ?",
 ["Avec une stratégie de groupe (GPO) liée à l'unité d'organisation Comptabilité"],
 ["Avec une GPO liée à tout le domaine, plus rapide à mettre en place et plus simple à suivre",
  "En réglant l'écran de veille à la main sur chaque poste",
  "En envoyant un mail de consigne aux comptables"],
 SYS, "Une GPO liée à une unité d'organisation ne s'applique qu'aux objets de cette OU. C'est centralisé, vérifiable, et les utilisateurs ne peuvent pas le contourner."),

("Le stagiaire doit pouvoir redémarrer le service web du serveur Linux, et rien d'autre. Quelle est la bonne solution ?",
 ["Une règle sudo qui l'autorise à lancer uniquement cette commande"],
 ["Lui donner le mot de passe du compte root",
  "L'ajouter au groupe sudo sans restriction, le temps de sa période de stage",
  "Passer les fichiers du service en chmod 777"],
 SYS, "Le fichier sudoers permet d'autoriser un utilisateur à exécuter une commande précise avec les droits root : c'est le principe du moindre privilège, et chaque usage est journalisé."),

("L'intranet ne répond plus. Sur le serveur, df -h affiche :\n\nSys. de fichiers  Taille  Utilisé  Dispo  Uti%  Monté sur\n/dev/sda1           30G      9G    21G   30%  /\n/dev/sda2           20G     20G      0  100%  /var\n\nQuelle est la cause la plus probable de la panne ?",
 ["La partition /var est pleine : le service ne peut plus écrire ses fichiers"],
 ["La partition / est presque vide : il manque des fichiers système indispensables au service",
  "Le disque /dev/sda1 est en panne et doit être remplacé",
  "Le serveur manque de mémoire vive pour le service web"],
 DIA, "/var contient notamment les journaux et les données des services. À 100 %, plus rien ne peut y être écrit et les services s'arrêtent. On cherche ce qui remplit la partition (souvent des journaux)."),

("Vous relancez le service web. systemctl status nginx affiche :\n\nActive: failed\nbind() to 0.0.0.0:80 failed (98: Address already in use)\n\nQue signifie ce message ?",
 ["Un autre programme utilise déjà le port 80"],
 ["L'adresse IP du serveur est utilisée par un autre poste",
  "Le pare-feu bloque le port 80 en entrée",
  "Le fichier de configuration de nginx a été supprimé"],
 DIA, "« Address already in use » sur 0.0.0.0:80 : le port 80 est déjà occupé par un autre processus (un autre serveur web, par exemple). nginx ne peut pas s'y mettre à l'écoute."),

("Quelle commande vous montre quel programme écoute sur le port 80 du serveur Linux ?",
 ["ss -tlnp"], ["ip a", "cat /etc/hosts", "systemctl enable nginx"],
 DIA, "ss -tlnp liste les ports TCP en écoute avec le processus associé. ip a affiche les adresses, /etc/hosts des correspondances de noms, et systemctl enable active un service au démarrage."),

("Les sauvegardes d'Atelier Nova sont faites chaque nuit sur un NAS, posé dans la même salle que les serveurs et toujours connecté au réseau. Que manque-t-il en priorité ?",
 ["Une copie hors site ou déconnectée du réseau"],
 ["Une deuxième sauvegarde sur le même NAS",
  "Une sauvegarde plus fréquente, toutes les heures",
  "Un NAS plus rapide, avec des disques SSD"],
 CYB, "Règle 3-2-1 : 3 copies, 2 supports, 1 hors site. Un incendie, un vol ou un rançongiciel qui chiffre le réseau détruirait ici les données ET la sauvegarde."),

# ================================================================ MERCREDI : l'incident
("MERCREDI, 10 h. La comptable vous transfère ce mail :\n\nDe : Direction <direction@atelier-n0va.example>\nObjet : URGENT virement fournisseur avant midi\n\nL'adresse normale de l'entreprise est @atelier-nova.example. Quel indice trahit la fraude ?",
 ["Le nom de domaine : un zéro remplace la lettre o"],
 ["Le mot « Direction » affiché comme nom d'expéditeur",
  "Le fait que le mail parle d'un fournisseur",
  "Le fait que le mail soit arrivé le matin"],
 CYB, "Le domaine imite celui de l'entreprise à un caractère près (typosquattage). Le nom affiché ne prouve rien : seul le domaine réel de l'adresse compte. L'urgence est un second signal."),

("Dans les en-têtes du même mail, vous lisez :\n\nFrom: direction@atelier-n0va.example\nReply-To: dir.nova.paiement@webmail.example\n\nQue signifie la ligne Reply-To ?",
 ["Les réponses partiront vers cette autre adresse, pas vers l'expéditeur affiché"],
 ["Le mail a été relu et validé par le serveur de messagerie avant d'être remis à la comptable",
  "Le mail a été envoyé en copie à cette autre adresse",
  "Le mail a été chiffré avec la clé de cette autre adresse"],
 CYB, "Reply-To indique où envoyer la réponse. Les fraudeurs l'utilisent pour récupérer les réponses sur une boîte qu'ils contrôlent, tout en affichant une adresse d'apparence légitime."),

("Le mail contenait une pièce jointe nommée facture_novembre.pdf.exe. Que pouvez-vous en dire ?",
 ["C'est un programme exécutable déguisé en document PDF"],
 ["C'est un PDF protégé par un mot de passe",
  "C'est un PDF compressé pour passer plus vite par la messagerie",
  "C'est un PDF signé par son auteur"],
 CYB, "Seule la dernière extension compte : .exe est un programme. La double extension (.pdf.exe) sert à tromper l'utilisateur, surtout quand Windows masque les extensions connues."),

("La comptable avoue avoir cliqué sur un lien du mail et saisi son mot de passe sur la page affichée. Que faites-vous en premier ?",
 ["Réinitialiser son mot de passe et fermer toutes ses sessions ouvertes"],
 ["Supprimer le mail de sa boîte de réception",
  "Attendre de voir si quelque chose d'anormal se produit sur son compte dans la journée",
  "Réinstaller entièrement son poste de travail"],
 CYB, "Le mot de passe est connu de l'attaquant : il faut le rendre inutilisable immédiatement et couper les sessions déjà ouvertes. Ensuite seulement, on analyse ce qui a été fait avec le compte."),

("Le journal de la messagerie montre pour le compte de la comptable :\n\n09:02  connexion réussie  Paris, France\n09:41  connexion réussie  Lagos, Nigeria\n09:43  règle créée : transférer tous les mails vers une adresse externe\n\nQue concluez-vous ?",
 ["Le compte est utilisé par un tiers, qui détourne les mails : il faut supprimer la règle"],
 ["La comptable est en déplacement : rien d'anormal",
  "Le journal contient une erreur de fuseau horaire",
  "La messagerie a créé cette règle toute seule pour sauvegarder les mails de la comptable"],
 CYB, "Deux connexions à 39 minutes d'écart depuis deux continents sont impossibles pour une même personne. La règle de transfert est une technique classique pour continuer à lire les mails après un changement de mot de passe."),

("L'antivirus identifie la pièce jointe grâce à son empreinte SHA-256. À quoi sert une empreinte (hash) dans ce cas ?",
 ["À reconnaître un fichier : deux fichiers identiques ont la même empreinte"],
 ["À chiffrer le fichier pour le rendre illisible",
  "À compresser le fichier pour l'analyser plus vite",
  "À retrouver le contenu d'origine du fichier à partir de sa seule empreinte SHA-256"],
 CYB, "Une fonction de hachage produit une empreinte de taille fixe, propre au contenu. Elle sert à identifier un fichier ou à vérifier son intégrité. Elle ne chiffre pas et ne se « déchiffre » pas."),

("Le journal du pare-feu montre, pour le poste de la comptable :\n\n10:01:00  192.168.10.42 -> 203.0.113.66:4444  autorisé\n10:02:00  192.168.10.42 -> 203.0.113.66:4444  autorisé\n10:03:00  192.168.10.42 -> 203.0.113.66:4444  autorisé\n\nQue vous évoque ce trafic ?",
 ["Un programme malveillant qui contacte régulièrement le serveur de l'attaquant"],
 ["Une mise à jour automatique de Windows",
  "Une synchronisation normale de l'horloge du poste",
  "Une sauvegarde du poste vers le NAS de l'entreprise, lancée automatiquement chaque minute"],
 CYB, "Une connexion sortante toutes les 60 secondes, vers une adresse externe et un port inhabituel, ressemble à une balise : le poste infecté vient chercher ses ordres auprès d'un serveur de commande."),

("Le poste de la comptable est allumé et probablement infecté. Quel est le bon réflexe ?",
 ["Le couper du réseau sans l'éteindre, pour garder les traces en mémoire"],
 ["L'éteindre immédiatement en maintenant le bouton d'alimentation",
  "Lancer une défragmentation du disque pour le nettoyer",
  "Le laisser connecté au réseau pour observer en direct ce que fait l'attaquant"],
 CYB, "Isoler le poste stoppe la propagation et la fuite de données. Le laisser allumé conserve la mémoire vive (processus, connexions), précieuse pour l'analyse."),

("La boîte mail piratée contenait des bulletins de paie. Que prévoit le RGPD pour une telle violation de données ?",
 ["La notifier à la CNIL dans les 72 heures si elle présente un risque pour les personnes"],
 ["La déclarer à la CNIL dans un délai d'un an",
  "La signaler uniquement à l'éditeur de la messagerie",
  "Ne rien déclarer tant qu'aucune plainte n'est déposée"],
 CYB, "Le responsable de traitement notifie la CNIL au plus tard 72 heures après avoir pris connaissance de la violation, sauf si elle ne présente pas de risque pour les personnes."),

("Après l'incident, cochez les mesures qui réduisent vraiment le risque d'hameçonnage (3 réponses attendues) :",
 ["Activer l'authentification multifacteur sur la messagerie",
  "Former régulièrement les salariés avec de faux mails d'exercice",
  "Filtrer les mails entrants et marquer ceux qui viennent de l'extérieur"],
 ["Masquer l'adresse de l'expéditeur pour alléger l'affichage des mails"],
 CYB, "MFA, sensibilisation et filtrage se complètent. Masquer l'adresse de l'expéditeur ferait disparaître le principal indice permettant de repérer une fraude."),

# ================================================================ JEUDI : scripts et automatisation
("JEUDI. Votre tuteur vous montre ce script Bash :\n\nfor u in alice bob\ndo\n    echo \"Compte : $u\"\ndone\n\nQu'affiche-t-il ?",
 ["Compte : alice puis Compte : bob, sur deux lignes"],
 ["Compte : $u, deux fois", "Compte : alice bob, affiché une seule fois sur une ligne", "Compte : u, deux fois"],
 SCR, "La boucle parcourt la liste : u vaut « alice », puis « bob ». Entre guillemets doubles, $u est remplacé par sa valeur."),

("Que fait cette commande sur le serveur Linux ?\n\ngrep \"Failed password\" /var/log/auth.log | wc -l",
 ["Elle compte les lignes du journal qui contiennent « Failed password »"],
 ["Elle supprime du journal toutes les lignes qui contiennent « Failed password »",
  "Elle affiche les mots de passe qui ont échoué",
  "Elle bloque les adresses qui ont échoué"],
 SCR, "grep garde les lignes contenant le texte, wc -l compte ces lignes : on obtient le nombre d'échecs d'authentification enregistrés."),

("Voici un extrait de /var/log/auth.log :\n\nFailed password for root from 203.0.113.45\nFailed password for admin from 203.0.113.45\nAccepted password for lea from 192.168.10.57\nFailed password for root from 198.51.100.7\nFailed password for test from 203.0.113.45\n\nCombien de tentatives échouées viennent de 203.0.113.45 ?",
 ["3"], ["4", "2", "5"],
 SCR, "Trois lignes « Failed password » contiennent 203.0.113.45 (root, admin, test). La quatrième vient de 198.51.100.7, et la ligne « Accepted » est une connexion réussie."),

("Qu'affiche ce code Python ?\n\nports = [22, 80, 443, 3389]\nfor p in ports:\n    if p > 100:\n        print(p)",
 ["443 puis 3389"], ["22 puis 80", "22, 80, 443 puis 3389", "Rien"],
 SCR, "La boucle passe sur chaque port et n'affiche que ceux strictement supérieurs à 100 : 443 et 3389."),

("Qu'affiche ce code Python ?\n\nservices = {\"lea\": \"compta\", \"tom\": \"informatique\"}\nprint(services[\"tom\"])",
 ["informatique"], ["tom", "compta", "2"],
 SCR, "Un dictionnaire associe une clé à une valeur. services[\"tom\"] renvoie la valeur associée à la clé « tom »."),

("Que fait cette commande PowerShell ?\n\nGet-ADUser -Filter * -Properties LastLogonDate | Where-Object { $_.LastLogonDate -lt (Get-Date).AddDays(-90) }",
 ["Elle liste les comptes qui ne se sont pas connectés depuis plus de 90 jours"],
 ["Elle supprime les comptes créés il y a plus de 90 jours",
  "Elle désactive pendant 90 jours les comptes qui ne se sont jamais connectés au domaine",
  "Elle liste les comptes qui expirent dans 90 jours"],
 SCR, "Get-ADUser récupère les comptes avec leur dernière connexion ; Where-Object ne garde que ceux dont cette date est antérieure (-lt) à aujourd'hui moins 90 jours. Rien n'est modifié."),

("Que fait ce script Bash ?\n\nif ping -c 1 192.168.20.5 > /dev/null\nthen\n    echo \"OK\"\nelse\n    echo \"PANNE\"\nfi",
 ["Il affiche OK si le serveur répond au ping, PANNE sinon"],
 ["Il affiche toujours OK puis PANNE",
  "Il envoie un ping au serveur toutes les secondes",
  "Il redémarre le serveur à distance s'il ne répond pas au ping"],
 SCR, "Le if teste le résultat de la commande ping (un seul paquet, affichage masqué). Si elle réussit, le script affiche OK ; sinon, PANNE."),

("Dans la table de planification (crontab) du serveur, vous lisez :\n\n0 2 * * * /opt/scripts/sauvegarde.sh\n\nQuand ce script est-il lancé ?",
 ["Tous les jours à 2 h 00"],
 ["Toutes les 2 heures, jour et nuit", "Le 2 de chaque mois", "Toutes les 2 minutes"],
 SCR, "Les cinq champs sont : minute, heure, jour du mois, mois, jour de la semaine. « 0 2 * * * » signifie minute 0, heure 2, tous les jours."),

("Un script de création de comptes, rangé sur un partage lisible par tous, contient la ligne :\n\n$motDePasse = \"NovaAdmin2026!\"\n\nQuel est le problème ?",
 ["Toute personne qui lit le script obtient le mot de passe de l'administrateur"],
 ["Le mot de passe est trop court pour un administrateur",
  "Le script va s'arrêter : PowerShell refuse les mots de passe",
  "Le mot de passe sera affiché en clair à l'écran à chaque lancement du script"],
 SCR, "Un secret écrit en clair dans un script est accessible à tous ceux qui peuvent lire le fichier, et se retrouve dans les sauvegardes et les copies. On utilise un coffre de secrets ou une saisie au lancement."),

("Le script sauvegarde.sh ne doit être lisible, modifiable et exécutable que par son propriétaire. Quelle commande utilisez-vous ?",
 ["chmod 700 sauvegarde.sh"],
 ["chmod 777 sauvegarde.sh", "chmod 644 sauvegarde.sh", "chmod 755 sauvegarde.sh"],
 SYS, "7 = lecture, écriture, exécution pour le propriétaire ; 0 = aucun droit pour le groupe ; 0 = aucun droit pour les autres."),

# ================================================================ VENDREDI : pare-feu, audit, bilan
("VENDREDI. Un prestataire a scanné l'adresse publique d'Atelier Nova depuis Internet :\n\n443/tcp   open   https\n445/tcp   open   microsoft-ds\n3389/tcp  open   ms-wbt-server\n\nQue faut-il fermer en priorité ?",
 ["Les ports 445 (partage de fichiers) et 3389 (bureau à distance)"],
 ["Le port 443, car le site web est le plus visible",
  "Aucun : un port ouvert n'est pas un risque",
  "Les trois ports sans distinction, quitte à couper le site web quelques jours"],
 CYB, "Le partage de fichiers Windows et le bureau à distance ne doivent jamais être exposés sur Internet : ce sont des cibles permanentes. Le port 443 est légitime pour un site web."),

("Le pare-feu lit ses règles de haut en bas et applique la première qui correspond :\n\n1. Autoriser  192.168.10.0/24  ->  Internet\n2. Bloquer    192.168.10.57    ->  Internet\n\nLe poste 192.168.10.57 peut-il aller sur Internet ?",
 ["Oui : la règle 1 s'applique avant la règle 2"],
 ["Non : la règle 2 le bloque",
  "Non : deux règles contradictoires bloquent tout",
  "Oui, mais seulement une fois sur deux"],
 RES, "192.168.10.57 fait partie de 192.168.10.0/24 : la règle 1 correspond en premier et le trafic est autorisé. Pour bloquer ce poste, la règle la plus précise doit être placée au-dessus."),

("Ce matin, tous les navigateurs affichent une alerte de sécurité en ouvrant l'intranet en HTTPS. Personne n'a touché à la configuration. Que vérifiez-vous en premier ?",
 ["La date d'expiration du certificat du serveur"],
 ["Le câble réseau du serveur web",
  "La version du navigateur installée sur chaque poste",
  "La taille du disque du serveur web"],
 DIA, "Une alerte qui apparaît d'un coup sur tous les postes, sans changement de configuration, fait d'abord penser à un certificat arrivé à expiration."),

("Atelier Nova active l'authentification multifacteur (MFA) sur le VPN. Contre quoi protège-t-elle surtout ?",
 ["Contre l'usage d'un mot de passe volé"],
 ["Contre les pannes du serveur VPN",
  "Contre les virus présents sur le poste",
  "Contre l'écoute du trafic sur le Wi-Fi"],
 CYB, "Avec la MFA, le mot de passe seul ne suffit plus : il faut un second facteur (application, clé). Un mot de passe récupéré par hameçonnage devient donc insuffisant."),

("Le stagiaire a été ajouté au groupe « Admins du domaine » pour pouvoir installer une imprimante. Qu'en pensez-vous ?",
 ["C'est excessif : il faut le retirer et lui déléguer uniquement ce droit"],
 ["C'est normal : installer une imprimante demande tous les droits sur le domaine",
  "C'est sans risque tant qu'il ne connaît pas le réseau",
  "C'est pratique : il pourra aider sur d'autres tâches"],
 CYB, "Principe du moindre privilège : chacun n'a que les droits nécessaires à sa tâche. Un compte administrateur du domaine compromis donne la main sur toute l'entreprise."),

("Une application interne enregistre les mots de passe des salariés en clair dans sa base de données. Que recommandez-vous ?",
 ["Les stocker hachés avec un sel, avec un algorithme prévu pour cela (bcrypt, Argon2)"],
 ["Les encoder en Base64 pour qu'ils ne soient pas lisibles",
  "Les laisser en clair, mais cacher la base derrière le pare-feu",
  "Les chiffrer avec une clé rangée dans la même base"],
 CYB, "Un hachage salé et lent rend les mots de passe inexploitables même si la base est volée. Base64 n'est qu'un encodage réversible, et une clé rangée avec les données ne protège rien."),

("L'éditeur du pare-feu publie un correctif de sécurité critique. Quelle est la bonne démarche ?",
 ["Sauvegarder la configuration, puis l'installer rapidement sur un créneau annoncé"],
 ["L'installer tout de suite en pleine journée, sans prévenir personne ni sauvegarder la configuration",
  "Attendre la prochaine maintenance annuelle",
  "Attendre qu'une attaque soit constatée"],
 CYB, "Un correctif critique sur un équipement exposé se traite vite, mais proprement : sauvegarde de la configuration, créneau annoncé, possibilité de revenir en arrière."),

("Quatre demandes arrivent en même temps. Laquelle traitez-vous en premier ?",
 ["La messagerie est en panne pour toute l'entreprise"],
 ["Un salarié veut un second écran",
  "L'imprimante du 2e étage n'a plus de toner",
  "Une collègue a oublié le mot de passe de son intranet"],
 DIA, "On priorise selon l'impact et l'urgence : une panne qui bloque toute l'entreprise passe avant une demande de confort ou un incident individuel."),

("Le serveur de fichiers est très lent tous les jours entre 12 h et 13 h, et seulement sur ce créneau. Quelle hypothèse vérifiez-vous en premier ?",
 ["Une sauvegarde ou une tâche planifiée qui tourne sur ce créneau"],
 ["Un disque dur en train de tomber en panne",
  "Une attaque par déni de service venue d'Internet, lancée chaque midi",
  "Un câble réseau abîmé sur le serveur"],
 DIA, "Un ralentissement régulier, à heure fixe, évoque d'abord une tâche planifiée (sauvegarde, analyse antivirus). Une panne matérielle ne respecte pas un horaire."),

("Dernière tâche de la semaine : modifier la configuration du switch principal. Cochez les précautions à prendre (3 réponses attendues) :",
 ["Sauvegarder la configuration actuelle",
  "Choisir un créneau et prévenir les utilisateurs concernés",
  "Prévoir comment revenir en arrière en cas de problème"],
 ["Faire la modification en pleine journée, pour voir tout de suite si elle gêne"],
 DIA, "Toute intervention en production se prépare : sauvegarde, créneau annoncé, plan de retour arrière. On ne teste pas un changement aux heures de pointe."),
]

Q = build(RAW)
FLOORS = {RES: 0.3, SYS: 0.3, CYB: 0.3, SCR: 0.3, DIA: 0.3}

if __name__ == "__main__":
    write("b3-v6", TITLE, DESC, "Bachelor 3 Cybersécurité", Q, FLOORS, shuffle_questions=False)
