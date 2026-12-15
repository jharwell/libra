// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.
/*!
 * Implementation of the abi command.
 */

// Imports
use clap;
use log::debug;

use crate::cmake;
use crate::preset;
use crate::runner;

use anyhow::Context;

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
#[derive(clap::Subcommand, Debug)]
pub enum ABISubCommand {
    /// Dump ABI info for a baseline.
    Dump,

    /// Check current ABI against a baseline.
    Check,
}
#[derive(clap::Args, Debug)]
pub struct CommonArgs {
    /// Continue building after errors. Only valid with {Ninja, Unix Makefiles}
    /// generators.
    #[arg(short = 'k', long, global = true)]
    pub keep_going: bool,

    /// Only this shared library (its CMake target name, e.g. `mylib`); runs
    /// abi-dump-<lib> / abi-check-<lib>. Default: all shared libraries.
    #[arg(short, long, value_name = "LIBRARY")]
    pub target: Option<String>, // None = all
}
#[derive(clap::Parser, Debug)]
pub struct ABIArgs {
    #[command(flatten)]
    pub configure: cmake::ConfigureArgs,

    #[command(flatten)]
    pub common: CommonArgs,

    #[command(subcommand)]
    pub command: ABISubCommand,
}

// ---------------------------------------------------------------------------
// Private API
// ---------------------------------------------------------------------------
/// `umbrella` is abi-dump or abi-check: its availability says whether the tool
/// was found. `target` is the umbrella itself or the per-library target, which
/// isn't listed in libra_targets.json.
fn run_target(
    ctx: &runner::Context,
    args: &ABIArgs,
    umbrella: &str,
    target: &str,
) -> anyhow::Result<()> {
    preset::ensure_project_root(ctx)?;
    let preset = preset::resolve(ctx, Some("abi"))?;
    let bdir = cmake::binary_dir(&preset)
        .with_context(|| format!("Resolving binary directory for preset '{preset}'"))?;

    cmake::ensure_configured(ctx, &preset, &bdir, &args.configure)?;

    if !ctx.dry_run {
        cmake::ensure_libra_feature_enabled(ctx, &preset, &bdir, "LIBRA_ABI")?;

        match cmake::target_status(umbrella, &preset, &bdir)? {
            cmake::TargetStatus::Unavailable(reason) => {
                anyhow::bail!("ABI target {} disabled (reason: {})", umbrella, reason);
            }
            cmake::TargetStatus::Available => {}
        }
    }

    let mut cmd = cmake::base_build(&preset);
    cmd.args(["--target", target]);
    if args.common.keep_going {
        cmd = cmake::with_keep_going(cmd, &preset)?;
    }
    ctx.run(&mut cmd)?;
    Ok(())
}

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------
pub fn run(ctx: &runner::Context, args: ABIArgs) -> anyhow::Result<()> {
    debug!("Begin");

    let umbrella = match &args.command {
        ABISubCommand::Dump => "abi-dump",
        ABISubCommand::Check => "abi-check",
    };
    let target = match &args.common.target {
        Some(lib) => format!("{umbrella}-{lib}"),
        None => umbrella.to_string(),
    };
    run_target(ctx, &args, umbrella, &target)?;

    Ok(())
}
