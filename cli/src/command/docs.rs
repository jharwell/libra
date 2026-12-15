// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.
/*!
 * Implementation of the docs command.
 */

// Imports
use log::{debug, warn};

use crate::cmake;
use crate::preset;
use crate::runner;

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
#[derive(clap::Args, Debug)]
pub struct CommonArgs {
    /// Continue building after errors. Only valid with {Ninja, Unix Makefiles}
    /// generators.
    #[arg(short = 'k', long, global = true)]
    pub keep_going: bool,
}

#[derive(clap::ValueEnum, Debug, Clone)]
pub enum BuildTarget {
    Sphinx,
    Api,
}

#[derive(clap::ValueEnum, Debug, Clone)]
pub enum CheckKind {
    Clang,
    Doxygen,
}

#[derive(clap::Parser, Debug)]
pub struct BuildArgs {
    #[arg(short, long)]
    pub target: Option<BuildTarget>, // None = all
}

#[derive(clap::Parser, Debug)]
pub struct CheckArgs {
    /// Check doxygen markup.
    #[arg(long, required = true)]
    pub kind: CheckKind,
}

#[derive(clap::Subcommand, Debug)]
pub enum DocsSubCommand {
    /// Build API/sphinx documentation targets.
    Build(BuildArgs),

    /// Check API docs for consistency/content validity.
    Check(CheckArgs),
}

#[derive(clap::Parser, Debug)]
pub struct DocsArgs {
    #[command(flatten)]
    pub configure: cmake::ConfigureArgs,

    #[command(flatten)]
    pub common: CommonArgs,

    #[command(subcommand)]
    pub command: DocsSubCommand,
}

// Traits

// ---------------------------------------------------------------------------
// Private API
// ---------------------------------------------------------------------------
/// Build `target`. When it's unavailable (tool not found) this is an error,
/// unless `skip_unavailable`, in which case it warns and returns `Ok(false)`:
/// the "run everything" forms do whatever the installed tools allow.
fn run_target(
    ctx: &runner::Context,
    args: &DocsArgs,
    target: &str,
    skip_unavailable: bool,
) -> anyhow::Result<bool> {
    preset::ensure_project_root(ctx)?;
    let preset = preset::resolve(ctx, Some("docs"))?;
    let bdir = cmake::ensure_binary_dir(&preset)?;

    cmake::ensure_configured(ctx, &preset, &bdir, &args.configure)?;

    if !ctx.dry_run {
        cmake::ensure_libra_feature_enabled(ctx, &preset, &bdir, "LIBRA_DOCS")?;

        match cmake::target_status(target, &preset, &bdir)? {
            cmake::TargetStatus::Unavailable(reason) if skip_unavailable => {
                warn!("Skipping docs target {}: unavailable ({})", target, reason);
                return Ok(false);
            }
            cmake::TargetStatus::Unavailable(reason) => {
                anyhow::bail!("Docs target {} disabled (reason: {})", &target, reason);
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
    Ok(true)
}

fn run_build_all(ctx: &runner::Context, args: &DocsArgs) -> anyhow::Result<()> {
    let api = run_target(ctx, args, "apidoc", true)?;
    let sphinx = run_target(ctx, args, "sphinxdoc", true)?;
    anyhow::ensure!(
        api || sphinx,
        "No docs targets available (neither apidoc nor sphinxdoc); see 'clibra info'"
    );
    Ok(())
}

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------
pub fn run(ctx: &runner::Context, args: DocsArgs) -> anyhow::Result<()> {
    debug!("Begin");

    match &args.command {
        DocsSubCommand::Build(build_args) => match &build_args.target {
            Some(BuildTarget::Api) => {
                run_target(ctx, &args, "apidoc", false)?;
            }
            Some(BuildTarget::Sphinx) => {
                run_target(ctx, &args, "sphinxdoc", false)?;
            }
            None => run_build_all(ctx, &args)?,
        },
        DocsSubCommand::Check(check_args) => match &check_args.kind {
            CheckKind::Clang => {
                run_target(ctx, &args, "apidoc-check-clang", false)?;
            }
            CheckKind::Doxygen => {
                run_target(ctx, &args, "apidoc-check-doxygen", false)?;
            }
        },
    }

    Ok(())
}
