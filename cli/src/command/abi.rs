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

    /// The target to operate on.
    #[arg(short, long)]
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
fn run_target(ctx: &runner::Context, args: &ABIArgs, target: &str) -> anyhow::Result<()> {
    preset::ensure_project_root(ctx)?;
    let preset = preset::resolve(ctx, Some("abi"))?;

    debug!("Begin");

    cmake::ensure_configured(ctx, &preset, &args.configure)?;

    if !ctx.dry_run {
        cmake::ensure_libra_feature_enabled(ctx, &preset, "LIBRA_ABI")?;

        match cmake::target_status(target, &preset)? {
            cmake::TargetStatus::Unavailable(reason) => {
                anyhow::bail!("ABI target {} disabled (reason: {})", &target, reason);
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
    preset::ensure_project_root(ctx)?;

    debug!("Begin");

    match &args.command {
        ABISubCommand::Dump => match &args.common.target {
            Some(t) => run_target(ctx, &args, t)?,
            None => run_target(ctx, &args, "abi-dump")?,
        },
        ABISubCommand::Check => match &args.common.target {
            Some(t) => run_target(ctx, &args, t)?,
            None => run_target(ctx, &args, "abi-check")?,
        },
    }

    Ok(())
}
