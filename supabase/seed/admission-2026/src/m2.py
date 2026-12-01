"""Admission Mastère 2 Cybersécurité 2026 (01/12/2026).

Vérifie qu'un candidat à l'entrée directe en M2 maîtrise ce qui est vu en M1 Cyber à Cybersup.
Base : « Maquette pédagogique Mastère Cybersécurité 2026/2028 » (Drive). Blocs retenus comme
relevant du M1 : cybersécurité opérationnelle et SOC, pentest, OSINT et CTI, sécurité périmétrique,
forensic et forensic cloud, sécurité cloud AWS, IoT et OT (fondamentaux), souveraineté numérique
et réglementations. Volontairement absents (M2) : pentest Active Directory approfondi, reverse
engineering, CEH Practical, hardening, DevSecOps, audit ISO 27001.

Usage : python3 supabase/seed/admission-2026/src/m2.py
"""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from _qcm import build, write

TITLE = "Admission Mastère 2 Cybersécurité 2026"
DESC = ("Au programme : 50 questions à choix multiples (une ou plusieurs bonnes réponses) sur le programme de "
        "première année de Mastère : SOC et détection, tests d'intrusion, renseignement sur la menace et OSINT, "
        "forensic et cloud, architecture, IoT et réglementation. Durée : 50 minutes. Une question à la fois, "
        "sans retour en arrière : une réponse validée est définitive.")

SOC = "SOC et détection"
PEN = "Tests d'intrusion"
CTI = "CTI et OSINT"
FOR = "Forensic et cloud"
ARC = "Architecture, IoT et réglementation"

RAW = [
# ================================================================ SOC et détection (10)
("Une règle du SIEM se déclenche quand une même adresse IP produit 10 échecs d'authentification, puis une réussite, en moins de 5 minutes. Que cherche-t-elle à détecter ?",
 ["Une attaque par force brute qui a fini par réussir"],
 ["Un utilisateur qui change de mot de passe après son expiration",
  "Une panne du contrôleur de domaine",
  "Un balayage de ports sur le serveur"],
 SOC, "La séquence « nombreux échecs puis succès depuis la même source » est la signature d'un mot de passe deviné. C'est le succès final qui rend l'alerte prioritaire."),

("Sur un contrôleur de domaine, vous voyez des centaines d'événements 4625 pour le compte svc-backup, suivis d'un événement 4624. Que décrivent ces deux identifiants ?",
 ["4625 : échec d'ouverture de session ; 4624 : ouverture de session réussie"],
 ["4625 : compte verrouillé ; 4624 : compte déverrouillé",
  "4625 : création de compte ; 4624 : suppression de compte",
  "4625 : ouverture de session réussie ; 4624 : fermeture de session par l'utilisateur"],
 SOC, "4625 trace un échec d'authentification, 4624 une ouverture de session réussie. Le verrouillage de compte correspond à l'événement 4740."),

("Quelle est la différence essentielle entre un antivirus classique et un EDR ?",
 ["L'EDR observe le comportement des processus et permet d'enquêter et d'isoler un poste"],
 ["L'EDR ne fonctionne que sur les serveurs, l'antivirus que sur les postes des utilisateurs",
  "L'EDR remplace le pare-feu, l'antivirus remplace le SIEM",
  "L'EDR se limite à comparer les fichiers à une base de signatures"],
 SOC, "L'antivirus classique repose surtout sur des signatures. L'EDR collecte la télémétrie des postes (processus, connexions, registre), détecte des comportements et offre des actions de réponse (isolement, arrêt de processus)."),

("L'EDR remonte cette chaîne de processus sur un poste de la comptabilité :\n\nWINWORD.EXE\n  └─ powershell.exe -nop -w hidden -enc SQBFAFgAIAAoAE4AZQB3...\n\nQuelle est l'interprétation la plus probable ?",
 ["Un document Word piégé a lancé une commande PowerShell encodée : il faut escalader"],
 ["Word installe une mise à jour en arrière-plan",
  "L'utilisateur a ouvert PowerShell depuis le menu Démarrer pendant qu'il rédigeait un document",
  "L'antivirus analyse le document avec PowerShell"],
 SOC, "Word n'a aucune raison légitime de lancer PowerShell, encore moins fenêtre masquée et commande encodée en Base64. C'est le schéma d'une macro malveillante (ATT&CK T1059.001)."),

("Une alerte « PowerShell suspect » se déclenche chaque nuit sur le script de sauvegarde, légitime, d'un administrateur. Que faites-vous ?",
 ["Ajouter une exclusion ciblée sur ce script et ce compte, puis documenter"],
 ["Désactiver la règle : elle produit trop d'alertes",
  "Ignorer désormais toutes les alertes PowerShell qui arrivent pendant la nuit",
  "Supprimer PowerShell des serveurs concernés"],
 SOC, "C'est un faux positif. On affine la règle par une exclusion précise (script, compte, machine) : désactiver la règle créerait un angle mort exploitable par un attaquant."),

("Dans un SOC, à quoi sert un SOAR ?",
 ["À automatiser les étapes de réponse : enrichir l'alerte, isoler, ouvrir un ticket"],
 ["À stocker les journaux pendant la durée légale, puis à les archiver automatiquement",
  "À chiffrer les échanges entre les analystes",
  "À scanner les vulnérabilités des serveurs"],
 SOC, "Le SOAR orchestre les outils et exécute des playbooks : enrichissement (réputation d'IP, hash), actions de confinement, création de tickets. Le SIEM, lui, collecte et corrèle."),

("Dans le guide NIST SP 800-61, dans quel ordre s'enchaînent les phases de la réponse à incident ?",
 ["Préparation ; détection et analyse ; confinement, éradication et récupération ; retour d'expérience"],
 ["Détection et analyse ; préparation ; retour d'expérience ; confinement, éradication et récupération",
  "Confinement, éradication et récupération ; détection et analyse ; préparation ; retour d'expérience",
  "Préparation ; confinement, éradication et récupération ; détection et analyse ; retour d'expérience"],
 SOC, "Le cycle NIST : on se prépare, on détecte et on analyse, on confine puis on éradique et on restaure, et on termine par les activités post-incident (leçons apprises)."),

("Pourquoi toutes les sources envoyées au SIEM doivent-elles être synchronisées sur la même horloge (NTP) ?",
 ["Pour reconstruire une chronologie fiable en croisant les journaux de plusieurs sources"],
 ["Pour réduire le volume de journaux à stocker",
  "Pour chiffrer les journaux pendant leur transport entre les sources et le SIEM central",
  "Pour accélérer la recherche dans les journaux"],
 SOC, "La corrélation repose sur l'ordre des événements. Des horloges décalées de quelques minutes rendent la chronologie d'une attaque fausse, voire inexploitable comme preuve."),

("Vous voulez tracer, sur les postes Windows, chaque création de processus avec sa ligne de commande complète. Quelle source vous le fournit ?",
 ["Sysmon, événement 1 (Process Create)"],
 ["Le journal DNS du contrôleur de domaine",
  "Le journal Application de Windows",
  "Les journaux du serveur DHCP"],
 SOC, "Sysmon (événement 1) enregistre chaque création de processus, avec la ligne de commande, le processus parent et l'empreinte du fichier. L'événement de sécurité 4688 le fait aussi, si l'audit est activé."),

("Cochez les sources à collecter en priorité pour détecter un déplacement latéral dans le réseau interne (3 réponses attendues) :",
 ["Les journaux d'authentification des contrôleurs de domaine",
  "La télémétrie EDR ou Sysmon des postes et des serveurs",
  "Les journaux des flux internes (pare-feu, NetFlow)"],
 ["Les journaux des files d'attente d'impression"],
 SOC, "Un déplacement latéral laisse des traces d'authentification (ouvertures de session réseau), de processus (exécution à distance) et de flux entre machines internes."),

# ================================================================ Tests d'intrusion (10)
("Avant de lancer le moindre scan chez un client, quel document est indispensable ?",
 ["Une autorisation écrite qui fixe le périmètre et les règles d'engagement"],
 ["La liste des mots de passe des administrateurs",
  "Le rapport du précédent test d'intrusion",
  "Un accord oral du responsable informatique, confirmé plus tard par téléphone"],
 PEN, "Sans autorisation écrite du propriétaire du système (périmètre, dates, règles d'engagement), un test d'intrusion est un accès frauduleux au sens du Code pénal."),

("Que fait cette commande ?\n\nnmap -sS -p- -T4 10.0.0.5",
 ["Un scan SYN de l'ensemble des ports TCP de la machine 10.0.0.5"],
 ["Un scan des ports UDP les plus courants de la machine 10.0.0.5",
  "Un ping de toutes les machines du réseau 10.0.0.0/24",
  "Un scan qui exploite les vulnérabilités trouvées sur 10.0.0.5"],
 PEN, "-sS : scan SYN (semi-ouvert). -p- : les 65 535 ports TCP. -T4 : cadence rapide. nmap ne fait ici que de la découverte, pas d'exploitation."),

("Un scan nmap -sV renvoie :\n\n80/tcp open http Apache httpd 2.4.49\n\nQuelle est la suite logique ?",
 ["Chercher les vulnérabilités connues de cette version précise, puis les vérifier"],
 ["Lancer immédiatement tous les exploits disponibles",
  "Conclure que le serveur est à jour, puisque sa version est affichée en clair",
  "Passer à une autre machine : le port 80 n'a pas d'intérêt"],
 PEN, "La détection de version sert à rechercher les CVE associées (ici, Apache 2.4.49 est connu pour une traversée de répertoires). On vérifie ensuite, dans le cadre des règles d'engagement."),

("Dans Burp Suite, vous remplacez id=1042 par id=1043 dans la requête GET /factures?id=1042 et vous obtenez la facture d'un autre client. De quelle faille s'agit-il ?",
 ["D'un contrôle d'accès défaillant (référence directe non sécurisée, IDOR)"],
 ["D'une injection SQL dans le paramètre id",
  "D'une faille XSS réfléchie",
  "D'une falsification de requête intersite (CSRF) sur le paramètre de la facture"],
 PEN, "L'application ne vérifie pas que l'objet demandé appartient à l'utilisateur connecté. C'est la catégorie A01 du Top 10 OWASP : Broken Access Control."),

("Sur un formulaire de connexion, saisir  ' OR '1'='1' --  dans le champ identifiant ouvre une session. Quelle correction recommandez-vous dans le rapport ?",
 ["Des requêtes préparées (paramétrées) côté serveur"],
 ["Un filtrage des apostrophes en JavaScript dans le navigateur",
  "Un mot de passe plus long pour les administrateurs",
  "Le passage du site en HTTPS"],
 PEN, "L'injection SQL vient de la concaténation de la saisie dans la requête. Les requêtes préparées séparent le code des données. Un filtrage côté navigateur se contourne en une requête."),

("Vous postez  <script>alert(1)</script>  dans un commentaire. La fenêtre s'affiche ensuite chez tous les visiteurs de la page. Comment s'appelle cette faille ?",
 ["Une XSS stockée"], ["Une XSS réfléchie", "Une injection SQL", "Une inclusion de fichier local"],
 PEN, "Le script est enregistré par le serveur puis servi à tous les visiteurs : c'est une XSS stockée (persistante). La XSS réfléchie ne touche que la victime qui suit un lien piégé."),

("Lors de l'audit d'un réseau Wi-Fi WPA2-Personnel, que devez-vous capturer pour tenter de retrouver la clé hors ligne ?",
 ["La poignée de main en quatre temps (4-way handshake) d'un client"],
 ["Le nom du réseau (SSID) diffusé par la borne",
  "L'adresse MAC de la borne Wi-Fi",
  "Une trame de balise (beacon) émise régulièrement par la borne"],
 PEN, "Le handshake capturé (ou le PMKID) permet de tester des mots de passe candidats hors ligne, avec un dictionnaire, sans plus solliciter le réseau."),

("Vous avez récupéré une base de hachages de mots de passe. Vous lancez hashcat avec le fichier rockyou.txt. De quel type d'attaque s'agit-il ?",
 ["Une attaque par dictionnaire"],
 ["Une attaque par force brute exhaustive",
  "Une attaque par rejeu",
  "Une attaque de l'homme du milieu"],
 PEN, "On teste une liste de mots de passe déjà connus (rockyou.txt) au lieu de toutes les combinaisons possibles. C'est bien plus rapide contre des mots de passe humains."),

("Pourquoi un testeur préfère-t-il souvent un reverse shell à un bind shell ?",
 ["La cible ouvre elle-même la connexion vers lui : le trafic sortant est moins filtré"],
 ["Le reverse shell est chiffré par défaut, pas le bind shell",
  "Le reverse shell donne toujours les droits administrateur",
  "Le reverse shell ne laisse aucune trace dans les journaux de la machine compromise"],
 PEN, "Avec un bind shell, il faut se connecter à un port ouvert sur la cible, souvent bloqué en entrée. Le reverse shell part de la cible vers l'attaquant, ce que les pare-feu laissent plus souvent passer."),

("À qui s'adresse la synthèse managériale d'un rapport de test d'intrusion, et que contient-elle ?",
 ["À la direction : les risques pour l'activité et les priorités, sans jargon technique"],
 ["Aux développeurs : le détail des requêtes et des charges utilisées pendant les tests",
  "Aux administrateurs : la liste complète des ports ouverts",
  "Au testeur : la liste des outils à relancer l'an prochain"],
 PEN, "La synthèse traduit les constats en risques métier et en décisions à prendre. Le détail technique reproductible figure dans la suite du rapport, pour les équipes techniques."),

# ================================================================ CTI et OSINT (10)
("Une note de quatre pages sur l'évolution des rançongiciels dans le secteur de la santé, destinée au comité de direction, relève de quel niveau de renseignement sur la menace ?",
 ["Stratégique"], ["Tactique", "Opérationnel", "Technique"],
 CTI, "Le niveau stratégique éclaire les décideurs : tendances, acteurs, risques pour l'organisation. Les niveaux opérationnel et tactique s'adressent aux équipes de défense (campagnes, modes opératoires, indicateurs)."),

("Selon la « pyramide de la douleur », quel type d'indicateur coûte le plus cher à l'attaquant lorsqu'on le détecte ?",
 ["Ses tactiques, techniques et procédures (TTP)"],
 ["Les empreintes (hash) de ses fichiers",
  "Les adresses IP de ses serveurs",
  "Les noms de domaine qu'il utilise pour ses serveurs"],
 CTI, "Un hash, une adresse IP ou un domaine se changent en quelques minutes. Modifier sa façon d'opérer (TTP) oblige l'attaquant à revoir ses outils et ses méthodes."),

("Dans MITRE ATT&CK, la technique T1566 (Phishing) est rattachée à quelle tactique ?",
 ["Accès initial (Initial Access)"],
 ["Persistance (Persistence)", "Exfiltration", "Élévation de privilèges (Privilege Escalation)"],
 CTI, "Les tactiques décrivent l'objectif de l'attaquant, les techniques la manière. L'hameçonnage sert à obtenir un premier point d'entrée : tactique Initial Access (TA0001)."),

("Quels sont les quatre sommets du modèle du Diamant (Diamond Model) ?",
 ["Adversaire, capacité, infrastructure, victime"],
 ["Reconnaissance, intrusion, exploitation, exfiltration",
  "Confidentialité, intégrité, disponibilité, traçabilité",
  "Stratégique, opérationnel, tactique, technique"],
 CTI, "Le modèle du Diamant décrit chaque événement d'intrusion par quatre éléments reliés : un adversaire utilise une capacité, via une infrastructure, contre une victime."),

("Un partenaire vous transmet un rapport marqué TLP:RED. Que pouvez-vous en faire ?",
 ["Le garder pour vous : il ne doit pas être diffusé au-delà des destinataires"],
 ["Le partager avec toute votre organisation",
  "Le partager avec vos clients et vos partenaires, sous accord de confidentialité",
  "Le publier, à condition de citer la source"],
 CTI, "TLP:RED : réservé aux seuls destinataires. TLP:AMBER : organisation (et clients si nécessaire). TLP:GREEN : communauté. TLP:CLEAR : diffusion libre."),

("Quelle est la différence entre STIX et TAXII ?",
 ["STIX est un format pour décrire la menace, TAXII un protocole pour l'échanger"],
 ["STIX est un protocole d'échange, TAXII un format de description",
  "STIX sert aux indicateurs réseau, TAXII aux indicateurs relevés sur les systèmes",
  "STIX est la version libre de TAXII, qui est payant"],
 CTI, "STIX structure le renseignement (indicateurs, acteurs, campagnes, relations) en JSON. TAXII définit comment les plateformes (OpenCTI, MISP) se le transmettent."),

("Que renvoie cette recherche Google ?\n\nsite:exemple.fr filetype:pdf \"confidentiel\"",
 ["Les PDF indexés du site exemple.fr qui contiennent le mot « confidentiel »"],
 ["Tous les fichiers confidentiels du serveur exemple.fr, même ceux qui ne sont pas publiés",
  "Les sites qui citent exemple.fr dans un PDF confidentiel",
  "Les PDF du site exemple.fr protégés par un mot de passe"],
 CTI, "Les opérateurs restreignent la recherche à un site, à un type de fichier et à une expression exacte. Google ne renvoie que ce qu'il a pu indexer, donc ce qui est publiquement accessible."),

("Vous devez consulter le profil d'un suspect sur un réseau social dans le cadre d'une enquête OSINT. Quelle précaution OPSEC s'impose ?",
 ["Utiliser un compte d'enquête dédié, depuis un environnement isolé"],
 ["Utiliser votre compte personnel, plus crédible",
  "Lui envoyer une demande d'ami pour consulter l'ensemble de son profil",
  "Vous connecter depuis le réseau de votre client"],
 CTI, "Un enquêteur ne doit pas révéler son identité ni celle de son employeur : compte dédié (avatar), machine virtuelle et connexion distinctes. Prendre contact avec la cible sort du cadre passif de l'OSINT."),

("Pendant une enquête OSINT, vous trouvez dans une fuite l'identifiant et le mot de passe d'un salarié de la cible. Pouvez-vous vous connecter pour vérifier qu'ils fonctionnent ?",
 ["Non : ce serait un accès frauduleux à un système d'information, même pour vérifier"],
 ["Oui : l'information est publique, donc son usage est libre dans le cadre d'une enquête",
  "Oui, à condition de ne rien modifier une fois connecté",
  "Oui, si vous prévenez ensuite le salarié concerné"],
 CTI, "L'OSINT se limite à la collecte passive de sources ouvertes. Utiliser un identifiant trouvé constitue un accès frauduleux à un système de traitement automatisé de données (article 323-1 du Code pénal), sauf autorisation écrite."),

("Une source est cotée « B2 » selon l'échelle de l'Amirauté. Que mesure cette cotation ?",
 ["Deux choses séparées : la fiabilité de la source et la crédibilité de l'information"],
 ["Le niveau de confidentialité de l'information",
  "L'ancienneté de l'information, en mois",
  "Le nombre de sources indépendantes qui confirment l'information, sur une échelle de A à F"],
 CTI, "La lettre (A à F) évalue la fiabilité de la source, le chiffre (1 à 6) la crédibilité de l'information. Une source fiable peut transmettre une information douteuse, et inversement."),

# ================================================================ Forensic et cloud (10)
("Vous intervenez sur un serveur compromis, encore allumé. Selon l'ordre de volatilité, que collectez-vous en premier ?",
 ["La mémoire vive"],
 ["L'image complète du disque", "Les sauvegardes de la semaine", "Les journaux archivés sur le SIEM"],
 FOR, "On collecte d'abord ce qui disparaît le plus vite : mémoire vive, connexions, processus. Le disque et les archives changent peu et peuvent attendre."),

("Pourquoi calcule-t-on l'empreinte (SHA-256) d'un disque avant et après en avoir fait l'image ?",
 ["Pour prouver que la copie est identique à l'original et n'a pas été altérée"],
 ["Pour compresser l'image et gagner de la place",
  "Pour chiffrer l'image avant de la transmettre",
  "Pour retrouver plus vite les fichiers supprimés lors de l'analyse de la copie"],
 FOR, "Deux empreintes identiques démontrent l'intégrité de la copie. C'est une condition pour que l'analyse, menée sur la copie, soit recevable."),

("À quoi sert la chaîne de preuves (chain of custody) ?",
 ["À tracer qui a détenu chaque preuve, quand, et ce qui en a été fait"],
 ["À classer les preuves par ordre d'importance",
  "À relier entre eux les indicateurs de compromission relevés sur les machines",
  "À chiffrer les preuves pendant leur transport"],
 FOR, "Chaque transfert et chaque manipulation sont consignés (qui, quand, quoi, empreinte). Sans cette traçabilité, une preuve peut être contestée devant un tribunal."),

("Avec Volatility, un processus n'apparaît pas dans la sortie de pslist, mais apparaît dans celle de psscan. Que faut-il en penser ?",
 ["Il est terminé ou volontairement masqué : il mérite une analyse"],
 ["C'est un processus système normal",
  "L'image mémoire est corrompue et ne peut plus servir à aucune analyse",
  "Le processus tourne sur une autre machine"],
 FOR, "pslist suit la liste chaînée des processus actifs, psscan recherche les structures en mémoire. Un processus vu seulement par psscan est soit terminé, soit retiré de la liste par un rootkit."),

("Dans une capture réseau, un poste émet des milliers de requêtes DNS du type :\n\na9f3k2l8x0q1.data.exemple-cdn.net\nb7d1m4z9p2w5.data.exemple-cdn.net\n\nQuelle hypothèse privilégiez-vous ?",
 ["Une exfiltration ou un canal de commande caché dans le DNS"],
 ["Une panne du serveur DNS interne",
  "Une navigation web intensive de l'utilisateur pendant sa pause déjeuner",
  "Une mise à jour de l'antivirus"],
 FOR, "Des sous-domaines longs, aléatoires et très nombreux vers un même domaine sont typiques d'un tunnel DNS : les données sont encodées dans le nom demandé."),

("Un compartiment S3 laissé en accès public a exposé des données clients. Selon le modèle de responsabilité partagée d'AWS, qui est responsable ?",
 ["Le client : la configuration des accès à ses données lui revient"],
 ["AWS : il est responsable de toutes les données hébergées chez lui",
  "AWS et le client, à parts égales",
  "Personne : un compartiment S3 est public par nature"],
 FOR, "AWS répond de la sécurité DU cloud (centres de données, matériel, hyperviseur). Le client répond de la sécurité DANS le cloud : identités, configurations, données."),

("Une application ne fait que lire les fichiers d'un seul compartiment S3. Sa politique IAM est :\n\n{ \"Effect\": \"Allow\", \"Action\": \"s3:*\", \"Resource\": \"*\" }\n\nQuel est le problème ?",
 ["Elle donne tous les droits S3 sur tous les compartiments : il faut la restreindre"],
 ["Elle est refusée par AWS : l'étoile n'est pas autorisée",
  "Elle ne donne aucun droit : il manque la clé Principal, obligatoire dans une politique",
  "Elle n'autorise que la lecture, pas l'écriture"],
 FOR, "Le moindre privilège impose de limiter l'action (s3:GetObject) et la ressource (l'ARN du compartiment concerné). Avec s3:* sur *, une compromission de l'application expose tout S3."),

("Dans un VPC AWS, quelle est la différence entre un groupe de sécurité (Security Group) et une ACL réseau (NACL) ?",
 ["Le groupe de sécurité est à états, au niveau de l'instance ; la NACL est sans état, au niveau du sous-réseau"],
 ["Le groupe de sécurité est sans état, au niveau du sous-réseau ; la NACL est à états, au niveau de l'instance",
  "Le groupe de sécurité filtre le trafic sortant, la NACL le trafic entrant",
  "Le groupe de sécurité s'applique aux utilisateurs, la NACL aux instances"],
 FOR, "Un groupe de sécurité autorise automatiquement les réponses (à états) et s'attache aux instances. Une NACL s'applique au sous-réseau et exige des règles dans les deux sens (sans état)."),

("Un incident touche un compte AWS. Quelle source vous dit qui a appelé quelle API, quand et depuis quelle adresse ?",
 ["CloudTrail"], ["CloudWatch Metrics", "AWS Config", "Amazon Macie"],
 FOR, "CloudTrail journalise les appels d'API du compte (identité, action, heure, adresse source). C'est la première source pour reconstituer un incident AWS."),

("Une instance EC2 est compromise. Quel est le bon enchaînement ?",
 ["L'isoler avec un groupe de sécurité restrictif, prendre un instantané des volumes, puis analyser"],
 ["La terminer immédiatement pour arrêter l'attaque",
  "La redémarrer pour vider la mémoire, puis l'analyser",
  "Supprimer ses volumes, puis recréer l'instance"],
 FOR, "Dans le cloud, les ressources sont éphémères : terminer l'instance détruit les preuves. On isole, on préserve (instantanés EBS, mémoire si possible), puis on analyse sur des copies."),

# ================================================================ Architecture, IoT et réglementation (10)
("Que fait un pare-feu à états (stateful) qu'un pare-feu sans état ne fait pas ?",
 ["Il suit les connexions et laisse passer automatiquement les réponses attendues"],
 ["Il déchiffre le trafic HTTPS pour l'inspecter",
  "Il bloque les fichiers malveillants par leur signature",
  "Il authentifie les utilisateurs avant de laisser passer leurs connexions sortantes"],
 ARC, "Le pare-feu à états garde en mémoire les connexions établies : le trafic de retour est autorisé sans règle dédiée. Le déchiffrement et l'inspection applicative relèvent du pare-feu de nouvelle génération."),

("Que fait cette règle Suricata ?\n\nalert tcp any any -> $HOME_NET 22 (msg:\"SSH brute force\"; flags:S; threshold: type threshold, track by_src, count 5, seconds 60; sid:1000001;)",
 ["Elle alerte quand une même source ouvre 5 connexions SSH en 60 secondes, sans bloquer"],
 ["Elle bloque toute connexion SSH vers le réseau interne",
  "Elle alerte à chaque connexion SSH, quelle que soit la source",
  "Elle bloque une source après 5 mots de passe SSH erronés"],
 ARC, "L'action « alert » génère une alerte sans couper le flux (il faudrait « drop » en mode IPS). Le seuil compte les paquets SYN vers le port 22 par adresse source : 5 en 60 secondes."),

("Où place-t-on un WAF et que protège-t-il ?",
 ["Devant l'application web : il inspecte les requêtes HTTP et bloque les injections ou les XSS"],
 ["Devant le routeur : il filtre les paquets par adresse et par port",
  "Sur les postes : il analyse les fichiers téléchargés",
  "Dans la base de données : il chiffre les tables sensibles"],
 ARC, "Le WAF travaille au niveau applicatif (couche 7), en amont de l'application. Il réduit le risque, mais ne remplace pas la correction des failles dans le code."),

("En quoi une approche ZTNA diffère-t-elle d'un VPN classique ?",
 ["Elle ouvre l'accès application par application, après vérification de l'identité et du poste"],
 ["Elle chiffre le trafic, ce que le VPN ne fait pas",
  "Elle donne accès à tout le réseau interne, mais plus rapidement",
  "Elle supprime l'authentification pour les postes de l'entreprise"],
 ARC, "Un VPN classique place l'utilisateur dans le réseau interne. Le ZTNA n'accorde qu'un accès à une application donnée, réévalué selon l'identité, l'état du poste et le contexte."),

("Un courtier MQTT (broker) est exposé sans authentification. Que permet cette commande ?\n\nmosquitto_sub -h 203.0.113.20 -t '#'",
 ["De s'abonner à tous les sujets et de lire tous les messages qui y circulent"],
 ["De supprimer tous les sujets du courtier",
  "De redémarrer à distance l'ensemble des objets connectés qui utilisent ce courtier",
  "De changer le mot de passe du courtier"],
 ARC, "Le caractère # est le joker multi-niveaux : on reçoit les messages de tous les sujets (topics). Sans authentification ni chiffrement, n'importe qui peut lire, et souvent publier."),

("Quelle est la principale faiblesse de sécurité du protocole Modbus/TCP ?",
 ["Il ne prévoit ni authentification ni chiffrement"],
 ["Il ne fonctionne que sur des liaisons série anciennes",
  "Il impose un mot de passe trop court",
  "Il est limité à dix équipements par réseau"],
 ARC, "Modbus a été conçu pour des réseaux isolés : toute machine capable de joindre l'automate peut lire ou écrire ses registres. La protection repose donc sur la segmentation et la surveillance."),

("Dans un environnement industriel (OT), quelle est la priorité en matière de sécurité ?",
 ["La disponibilité de l'installation et la sûreté des personnes"],
 ["La confidentialité des données, comme en informatique de gestion",
  "L'application immédiate de chaque correctif publié",
  "Le chiffrement systématique de tous les échanges"],
 ARC, "En OT, un arrêt ou un comportement imprévu peut avoir des conséquences physiques. La disponibilité et la sûreté passent avant la confidentialité, et un correctif ne s'applique qu'après qualification."),

("Que prévoit la directive NIS2 lorsqu'une entité concernée subit un incident important ?",
 ["Une alerte précoce sous 24 heures, puis une notification sous 72 heures"],
 ["Une notification unique sous un mois",
  "Une déclaration à la CNIL sous 72 heures, quel que soit le type d'incident",
  "Aucune déclaration si l'incident est résolu en interne"],
 ARC, "NIS2 impose une alerte précoce à l'autorité compétente ou au CSIRT sous 24 heures, une notification d'incident sous 72 heures, puis un rapport final sous un mois."),

("À qui s'applique le règlement européen DORA ?",
 ["Aux entités financières et à leurs prestataires de services informatiques critiques"],
 ["À toutes les entreprises de plus de 50 salariés",
  "Aux fabricants d'objets connectés vendus en Europe",
  "Aux hébergeurs de données de santé"],
 ARC, "DORA (résilience opérationnelle numérique) vise le secteur financier : banques, assurances, sociétés de gestion, et leurs prestataires TIC critiques. Les produits connectés relèvent du Cyber Resilience Act."),

("Pourquoi le CLOUD Act américain pose-t-il une question de souveraineté pour une entreprise européenne ?",
 ["Les autorités américaines peuvent exiger des données d'un fournisseur américain, même hébergées en Europe"],
 ["Il interdit aux entreprises européennes d'utiliser un cloud américain",
  "Il oblige à stocker les données européennes aux États-Unis",
  "Il supprime l'application du RGPD aux données hébergées dans le cloud"],
 ARC, "Le CLOUD Act s'applique aux fournisseurs soumis au droit américain, quel que soit le lieu d'hébergement. D'où l'intérêt des offres qualifiées SecNumCloud pour les données sensibles."),
]

Q = build(RAW)
FLOORS = {SOC: 0.3, PEN: 0.3, CTI: 0.3, FOR: 0.3, ARC: 0.3}

if __name__ == "__main__":
    write("m2", TITLE, DESC, "Mastère 2 Cybersécurité", Q, FLOORS, shuffle_questions=True)
