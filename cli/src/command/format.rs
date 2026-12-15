// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.
/*!
 * Implementation of the format command.
 */

// Imports
use clap;
use log::{debug, warn};

use crate::cmake;
use crate::preset;
use crate::runner;

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
#[derive(clap::Parser, Debug)]
pub struct FormatArgs {
    #[command(flatten)]
    pub configure: cmake::ConfigureArgs,

    /// The check to run. Defaults to nothing.
    #[arg(short, long)]
    pub check: Option<CheckKind>,

    /// Continue building after errors. Only valid with {Ninja, Unix Makefiles}
    /// generators.
    #[arg(short = 'k', long)]
    pub keep_going: bool,
}

// Traits
#[derive(clap::ValueEnum, Debug, Clone)]
pub enum CheckKind {
    Clang,
    Cmake,
}

// ---------------------------------------------------------------------------
// Private API
// ---------------------------------------------------------------------------
/// Build `target`. When it's unavailable (tool not found) this is an error,
/// unless `skip_unavailable`, in which case it warns and returns `Ok(false)`:
/// the "run everything" forms do whatever the installed tools allow.
pub fn run_target(
    ctx: &runner::Context,
    args: &FormatArgs,
    target: &str,
    skip_unavailable: bool,
) -> anyhow::Result<bool> {
    preset::ensure_project_root(ctx)?;
    debug!("Begin");

    let preset = preset::resolve(ctx, Some("format"))?;
    let bdir = cmake::ensure_binary_dir(&preset)?;

    cmake::ensure_configured(&ctx, &preset, &bdir, &args.configure)?;

    if !ctx.dry_run {
        cmake::ensure_libra_feature_enabled(ctx, &preset, &bdir, "LIBRA_FORMAT")?;

        match cmake::target_status(target, &preset, &bdir)? {
            cmake::TargetStatus::Unavailable(reason) if skip_unavailable => {
                warn!("Skipping format target {}: unavailable ({})", target, reason);
                return Ok(false);
            }
            cmake::TargetStatus::Unavailable(reason) => {
                anyhow::bail!("Format target {} disabled (reason: {})", &target, reason);
            }
            cmake::TargetStatus::Available => {}
        }
    }
    let mut cmd = cmake::base_build(&preset);
    cmd.args(["--target", target]);
    if args.keep_going {
        cmd = cmake::with_keep_going(cmd, &preset)?;
    }
    ctx.run(&mut cmd)?;
    Ok(true)
}

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------
pub fn run(ctx: &runner::Context, args: FormatArgs) -> anyhow::Result<()> {
    preset::ensure_project_root(ctx)?;

    debug!("Begin");

    match args.check {
        Some(CheckKind::Clang) => {
            run_target(ctx, &args, "format-check-clang", false)?;
        }
        Some(CheckKind::Cmake) => {
            run_target(ctx, &args, "format-check-cmake", false)?;
        }
        None => {
            // Run every formatter that's available, so the result doesn't
            // depend on which one happens to be missing.
            let clang = run_target(ctx, &args, "format-clang", true)?;
            let cmake = run_target(ctx, &args, "format-cmake", true)?;
            anyhow::ensure!(
                clang || cmake,
                "No formatters available (neither clang-format nor cmake-format found)"
            );
        }
    }

    Ok(())
}
