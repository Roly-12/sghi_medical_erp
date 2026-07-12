#!/usr/bin/env python3
"""
Validateur de structure Vue - Trouve les tags mal fermés
"""
import re
import os
from pathlib import Path

def check_vue_file(filepath):
    """Vérifie la structure d'un fichier Vue"""
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # Extraire le template
    template_match = re.search(r'<template[^>]*>(.*?)</template>', content, re.DOTALL)
    if not template_match:
        return []
    
    template = template_match.group(1)
    lines = template.split('\n')
    
    # Pile de tags ouvert
    stack = []
    errors = []
    
    # Tags qui se ferment eux-mêmes
    self_closing = {'br', 'hr', 'img', 'input', 'meta', 'link', 'area', 'base', 'col', 'embed', 'source', 'track', 'wbr'}
    
    for i, line in enumerate(lines, 1):
        # Tags d'ouverture
        open_tags = re.findall(r'<(\w+)(?:\s[^>]*)?>(?!<)', line)
        for tag in open_tags:
            if tag not in self_closing:
                stack.append((tag, i))
        
        # Tags de fermeture
        close_tags = re.findall(r'</(\w+)>', line)
        for tag in close_tags:
            if stack and stack[-1][0] == tag:
                stack.pop()
            elif stack:
                errors.append(f"  Line {i}: Tag </{tag}> sans correspondance (esperait </{stack[-1][0]}>)")
            else:
                errors.append(f"  Line {i}: Tag </{tag}> fermé sans ouverture")
    
    # Vérifier les tags restants
    for tag, line_opened in stack:
        errors.append(f"  Line {line_opened}: Tag <{tag}> jamais fermé")
    
    return errors

# Scanner tous les fichiers Vue
frontend_path = Path('frontend/src')
vue_files = list(frontend_path.rglob('*.vue'))

print(f"🔍 Vérification de {len(vue_files)} fichiers Vue...\n")

all_errors = {}
for vue_file in sorted(vue_files):
    errors = check_vue_file(vue_file)
    if errors:
        rel_path = str(vue_file.relative_to('frontend/src'))
        all_errors[rel_path] = errors

if all_errors:
    print(f"❌ {len(all_errors)} fichiers avec des erreurs:\n")
    for filepath, errors in all_errors.items():
        print(f"  📄 {filepath}")
        for error in errors:
            print(error)
        print()
else:
    print("✅ Tous les fichiers Vue ont une structure correcte!")
