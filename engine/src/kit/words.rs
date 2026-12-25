use super::path::through_all;
use crate::Random;
use serde_json::{Value, json};
use std::collections::{BTreeMap, HashSet, VecDeque};

/// Fills a board with a theme's words, end to end along one path, so every letter belongs to a word.
pub fn trail(rows: usize, cols: usize, theme: &Value, asleep: usize, random: &mut Random) -> Result<Value, String> {
    let name = theme["name"].as_str().unwrap_or_default();
    let mut words: Vec<String> = theme["words"].as_array().ok_or("A theme needs words")?.iter().filter_map(Value::as_str).map(str::to_uppercase).collect();
    for _ in 0..4000 {
        random.shuffle(&mut words);
        let mut left = rows * cols;
        let mut picked = Vec::new();
        for word in &words {
            // (Never leave a gap too short for any word)
            if word.len() <= left && (word.len() == left || left - word.len() > 2) {
                left -= word.len();
                picked.push(word.clone());
            }
        }
        if left > 0 {
            continue;
        }
        let path = through_all(rows, cols, random);
        let mut board = vec![vec![String::new(); cols]; rows];
        let mut at = 0;
        let mut solution = Vec::new();
        for word in &picked {
            let cells = &path[at..at + word.len()];
            for (letter, &(r, c)) in word.chars().zip(cells) {
                board[r][c] = letter.to_string();
            }
            solution.push(json!({ "word": word, "cells": cells }));
            at += word.len();
        }
        // Letters that aren't told, at most one in three of a word, and never the one it begins with
        let mut dark = Vec::new();
        for turn in 0..asleep {
            let word = &path[solution_start(&picked, turn % picked.len())..][..picked[turn % picked.len()].len()];
            let left: Vec<_> = word[1..].iter().filter(|cell| !dark.contains(*cell)).collect();
            if (word.len() - 1 - left.len() + 1) * 3 <= word.len() {
                dark.extend(random.pick(&left).map(|&&cell| cell));
            }
        }
        return Ok(json!({ "rows": rows, "cols": cols, "theme": name, "letters": board, "asleep": dark, "solution": solution }));
    }
    Err(format!("The words of {name} can't fill a board of {rows} by {cols}"))
}

/// Where a word begins on the path that all of them lie along.
fn solution_start(words: &[String], n: usize) -> usize {
    words[..n].iter().map(String::len).sum()
}

fn one_apart(a: &str, b: &str) -> bool {
    a.len() == b.len() && a.bytes().zip(b.bytes()).filter(|(x, y)| x != y).count() == 1
}

/// Two words with a way between them, one letter at a time, that takes exactly `steps`.
pub fn ladder(words: &[String], steps: usize, random: &mut Random) -> Result<Value, String> {
    for _ in 0..300 {
        let Some(from) = random.pick(words) else { break };
        let mut back: BTreeMap<&str, &str> = BTreeMap::new();
        let mut far: Vec<Vec<&str>> = vec![vec![from]];
        let mut next = VecDeque::from([(from.as_str(), 0)]);
        while let Some((word, d)) = next.pop_front() {
            if d == steps {
                break;
            }
            for to in words {
                if to != from && !back.contains_key(to.as_str()) && one_apart(word, to) {
                    back.insert(to, word);
                    if far.len() == d + 1 {
                        far.push(Vec::new());
                    }
                    far[d + 1].push(to);
                    next.push_back((to, d + 1));
                }
            }
        }
        if let Some(&to) = far.get(steps).and_then(|at| random.pick(at)) {
            let mut solution = vec![to];
            while let Some(&word) = back.get(solution[solution.len() - 1]) {
                solution.push(word);
            }
            solution.reverse();
            return Ok(json!({ "from": from, "to": to, "steps": steps, "solution": solution }));
        }
    }
    Err(String::from("No two of the words are that far apart"))
}

/// Whether a word can be made from some letters, using each once.
fn makes(letters: &str, word: &str) -> bool {
    let mut left: Vec<u8> = letters.bytes().collect();
    word.bytes().all(|b| left.iter().position(|&l| l == b).map(|i| left.swap_remove(i)).is_some())
}

pub fn letters(from: &[String], known: &HashSet<&str>, least: usize, most: usize, random: &mut Random) -> Result<Value, String> {
    for _ in 0..500 {
        let Some(word) = random.pick(from) else { break };
        let mut found: Vec<&str> = known.iter().copied().filter(|w| w.len() <= word.len() && makes(word, w)).collect();
        if !(least..=most).contains(&found.len()) {
            continue;
        }
        found.sort_by_key(|w| (w.len(), *w));
        let mut letters: Vec<String> = word.to_uppercase().chars().map(String::from).collect();
        random.shuffle(&mut letters);
        return Ok(json!({ "letters": letters, "word": word, "solution": found }));
    }
    Err(String::from("None of the words make that many others"))
}

/// Swaps every letter of a quote for another, never itself.
pub fn cipher(quotes: &[Value], given: usize, random: &mut Random) -> Result<Value, String> {
    let quote = random.pick(quotes).ok_or("There are no quotes")?;
    let text = quote["text"].as_str().ok_or("A quote needs text")?.to_uppercase();
    let plain: Vec<char> = ('A'..='Z').collect();
    let mut code = plain.clone();
    while plain.iter().zip(&code).any(|(a, b)| a == b) {
        random.shuffle(&mut code);
    }
    let hidden: String = text.chars().map(|ch| plain.iter().position(|&p| p == ch).map_or(ch, |i| code[i])).collect();
    let mut used: Vec<char> = plain.iter().copied().filter(|&p| text.contains(p)).collect();
    random.shuffle(&mut used);
    let shown: Vec<String> = used.iter().take(given).map(|&p| code[(p as u8 - b'A') as usize].to_string()).collect();
    let solution: BTreeMap<String, String> = plain.iter().zip(&code).map(|(p, c)| (c.to_string(), p.to_string())).collect();
    Ok(json!({ "text": hidden, "by": quote["by"], "given": shown, "solution": solution }))
}
